import { Injectable, OnModuleDestroy } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import type { Server } from 'node:http';
import WebSocket, { WebSocketServer } from 'ws';
import { ActivityListener } from './activity-listener.js';
import { PrismaService } from '../prisma/prisma.service.js';

type Client = { socket: WebSocket; token?: string; userId?: string; watch?: string;
  busy: boolean; frames: number; window: number; lastSeen: number; typingAt: number };
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

@Injectable()
export class MessagingRealtimeService implements OnModuleDestroy {
  private readonly clients = new Set<Client>();
  private wss?: WebSocketServer;
  private sweep?: ReturnType<typeof setInterval>;
  private readonly activityListener = new ActivityListener(id=>this.activityChanged(id));
  constructor(private readonly jwt: JwtService, private readonly prisma: PrismaService) {}

  attach(server: Server, allowOrigin: (origin: string | undefined) => boolean) {
    if (this.wss) return;
    const wss = new WebSocketServer({ noServer: true, maxPayload: 4096, perMessageDeflate: false });
    this.wss = wss;
    server.on('upgrade', (req, socket, head) => {
      if (req.url !== '/messaging/socket') { socket.destroy(); return; }
      if (!allowOrigin(req.headers.origin) || this.clients.size >= 500) {
        socket.destroy(); return;
      }
      wss.handleUpgrade(req, socket, head, ws => wss.emit('connection', ws, req));
    });
    wss.on('connection', socket => {
      const client: Client = { socket, busy: false, frames: 0, window: Date.now(), lastSeen: Date.now(), typingAt: 0 };
      this.clients.add(client);
      socket.on('error', () => socket.terminate());
      socket.on('close', () => {
        this.clients.delete(client);
        if (client.userId) void this.refreshPresenceFor(client.userId);
      });
      socket.on('message', (data, binary) => {
        if (binary) { socket.close(1003); return; }
        const now = Date.now();
        if (now - client.window >= 1000) { client.frames = 0; client.window = now; }
        if (++client.frames > 8) { socket.close(1008); return; }
        if (client.busy) return;
        client.busy = true;
        void this.receive(client, data.toString()).catch(() => socket.close(1008))
          .finally(() => { client.busy = false; });
      });
    });
    this.sweep = setInterval(() => {
      const now = Date.now();
      for (const client of this.clients) {
        if (now - client.lastSeen > (client.userId ? 35_000 : 10_000)) client.socket.terminate();
      }
    }, 5000);
    this.sweep.unref();
    this.activityListener.start();
  }

  private send(client: Client, value: object) {
    if (client.socket.readyState === WebSocket.OPEN && client.socket.bufferedAmount < 64_000) {
      client.socket.send(JSON.stringify(value));
    }
  }

  private async identity(token: string) {
    const payload = await this.jwt.verifyAsync<{ sub: string; v: number }>(token);
    if (typeof payload.sub !== 'string' || !uuid.test(payload.sub)) throw Error('Invalid identity');
    const user = await this.prisma.user.findUnique({ where: { id: payload.sub },
      select: { id: true, status: true, emailVerifiedAt: true, tokenVersion: true } });
    if (!user || user.status !== 'ACTIVE' || !user.emailVerifiedAt || user.tokenVersion !== payload.v) {
      throw Error('Session invalid');
    }
    return user.id;
  }

  private async authorized(client: Client) {
    if (!client.token || !client.userId || await this.identity(client.token) !== client.userId) {
      throw Error('Unauthenticated');
    }
    return client.userId;
  }

  private async peer(userId: string, conversationId: string) {
    const row = await this.prisma.conversation.findFirst({
      where: { id: conversationId, blockedByOne: false, blockedByTwo: false,
        OR: [{ participantOneId: userId }, { participantTwoId: userId }],
        participantOne: { status: 'ACTIVE', emailVerifiedAt: { not: null } },
        participantTwo: { status: 'ACTIVE', emailVerifiedAt: { not: null } } },
      select: { participantOneId: true, participantTwoId: true },
    });
    return row ? (row.participantOneId === userId ? row.participantTwoId : row.participantOneId) : null;
  }

  private async presence(client: Client) {
    const id = client.watch;
    if (!id) return;
    const actor = await this.authorized(client);
    const peer = await this.peer(actor, id);
    let online = false;
    if (peer) {
      for (const other of this.clients) {
        if (other.userId !== peer) continue;
        try { await this.authorized(other); online = true; break; }
        catch { other.socket.close(1008); }
      }
    }
    if (client.watch === id) this.send(client, { type: 'presence', conversationId: id, online });
  }

  private async refreshPresenceFor(userId: string) {
    for (const client of this.clients) {
      if (!client.watch || client.userId === userId) continue;
      try {
        const actor = await this.authorized(client);
        if (await this.peer(actor, client.watch) === userId) await this.presence(client);
      } catch { client.socket.close(1008); }
    }
  }

  private async receive(client: Client, raw: string) {
    const data = JSON.parse(raw);
    if (!data || typeof data !== 'object') throw Error('Invalid frame');
    if (!client.userId) {
      if (data.type !== 'auth' || typeof data.token !== 'string' || data.token.length > 3000) throw Error('Authentication required');
      const userId = await this.identity(data.token);
      if (client.socket.readyState !== WebSocket.OPEN) return;
      if ([...this.clients].filter(c => c.userId === userId).length >= 8) throw Error('Too many connections');
      client.token = data.token; client.userId = userId; client.lastSeen = Date.now();
      this.send(client, { type: 'ready' });
      void this.refreshPresenceFor(userId);
      return;
    }
    const actor = await this.authorized(client);
    client.lastSeen = Date.now();
    if (data.type === 'ping') {
      this.send(client, { type: 'pong' });
      await this.presence(client);
      return;
    }
    if (data.type === 'unwatch') { client.watch = undefined; return; }
    if (typeof data.conversationId !== 'string' || !uuid.test(data.conversationId)) throw Error('Invalid conversation');
    const id = data.conversationId;
    if (data.type === 'watch') {
      client.watch = id;
      await this.presence(client);
      return;
    }
    if (data.type === 'typing' && client.watch === id && Date.now() - client.typingAt >= 800) {
      client.typingAt = Date.now();
      const peer = await this.peer(actor, id);
      if (!peer) return;
      for (const target of this.clients) {
        if (target.userId !== peer || target.watch !== id) continue;
        try {
          await this.authorized(target);
          if (target.watch === id) this.send(target, { type: 'typing', conversationId: id });
        } catch { target.socket.close(1008); }
      }
    }
  }

  // Only invalidate authenticated participants. No message content on sockets.
  changed(ids: string[], conversationId: string, incomingTo?: string) {
    for (const client of this.clients) {
      if (!client.userId || !ids.includes(client.userId)) continue;
      void this.authorized(client).then(actor => {
        this.send(client, { type: 'changed', conversationId, incoming: actor === incomingTo });
        if (client.watch === conversationId) return this.presence(client);
      }).catch(() => client.socket.close(1008));
    }
  }

  private activityChanged(id:string) {
    for (const client of this.clients) {
      if (client.userId!==id) continue;
      void this.authorized(client).then(()=>this.send(client,{type:'activity_changed'}))
        .catch(()=>client.socket.close(1008));
    }
  }

  onModuleDestroy() {
    this.activityListener.stop();
    if (this.sweep) clearInterval(this.sweep);
    for (const client of this.clients) client.socket.terminate();
    this.wss?.close();
    this.clients.clear();
  }
}
