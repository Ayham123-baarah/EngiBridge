import { randomUUID } from 'node:crypto';
import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import type { App } from 'supertest/types.js';
import { AppModule } from '../src/app.module.js';
import { PrismaService } from '../src/prisma/prisma.service.js';

describe('Direct conversations (disposable PostgreSQL)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  const users: string[] = [];
  const password = 'MessagingTest123';

  beforeAll(async () => {
    const fixture = await Test.createTestingModule({ imports: [AppModule] }).compile();
    app = fixture.createNestApplication();
    app.useGlobalPipes(new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true, transform: true }));
    await app.init();
    prisma = app.get(PrismaService);
  }, 30_000);

  afterAll(async () => {
    try {
      if (prisma) await prisma.user.deleteMany({ where: { id: { in: users } } });
    } finally {
      await app?.close();
    }
  }, 30_000);

  const server = () => app.getHttpServer();
  const endpoint = '/messaging/conversations';
  async function account(role: 'USER' | 'ADMIN' | 'OWNER' = 'USER', verified = true) {
    const email = 'message-' + randomUUID() + '@example.com';
    const result = await request(server()).post('/auth/register')
      .send({ email, password, name: 'Messaging Test' }).expect(201);
    const id = result.body.user.id as string;
    users.push(id);
    await prisma.user.update({ where: { id }, data: { role, emailVerifiedAt: verified ? new Date() : null } });
    const signed = await request(server()).post('/auth/login').send({ email, password }).expect(201);
    return { id, auth: { Authorization: 'Bearer ' + signed.body.accessToken } };
  }

  it('deduplicates simultaneous reverse starts and exposes only safe fields', async () => {
    const a = await account();
    const b = await account();
    const [one, two] = await Promise.all([
      request(server()).post(endpoint).set(a.auth).send({ recipientId: b.id }).expect(200),
      request(server()).post(endpoint).set(b.auth).send({ recipientId: a.id }).expect(200),
    ]);
    expect(one.body.id).toBe(two.body.id);
    const [participantOneId, participantTwoId] = [a.id, b.id].sort();
    expect(await prisma.conversation.count({ where: { participantOneId, participantTwoId } })).toBe(1);
    expect(one.body.participantOne).toEqual({ id: participantOneId, name: 'Messaging Test' });
    expect(one.body.participantTwo).toEqual({ id: participantTwoId, name: 'Messaging Test' });
    await request(server()).get(endpoint + '/' + one.body.id).set(a.auth).expect(200);
    await request(server()).get(endpoint + '/' + one.body.id).set(b.auth).expect(200);
  }, 30_000);

  it('rejects unauthenticated, unverified, invalid and self requests', async () => {
    const a = await account();
    const unverified = await account('USER', false);
    await request(server()).post(endpoint).send({ recipientId: a.id }).expect(401);
    await request(server()).post(endpoint).set(unverified.auth).send({ recipientId: a.id }).expect(403);
    await request(server()).post(endpoint).set(a.auth).send({ recipientId: unverified.id }).expect(404);
    await request(server()).post(endpoint).set(a.auth).send({ recipientId: a.id.toUpperCase() }).expect(400);
    await request(server()).post(endpoint).set(a.auth).send({ recipientId: 'not-a-uuid' }).expect(400);
    await request(server()).post(endpoint).set(a.auth).send({ recipientId: randomUUID(), senderId: a.id }).expect(400);
    await request(server()).post(endpoint).set(a.auth).send({ recipientId: randomUUID() }).expect(404);
  }, 30_000);

  it('does not grant administrators access to private conversations and respects suspension', async () => {
    const a = await account();
    const b = await account();
    const admin = await account('ADMIN');
    const owner = await account('OWNER');
    const opened = await request(server()).post(endpoint).set(a.auth).send({ recipientId: b.id }).expect(200);
    const url = endpoint + '/' + opened.body.id;
    await request(server()).get(url).set(admin.auth).expect(404);
    await request(server()).get(url).set(owner.auth).expect(404);
    await prisma.user.update({ where: { id: b.id }, data: { status: 'SUSPENDED' } });
    await request(server()).get(url).set(b.auth).expect(401);
    await request(server()).post(endpoint).set(a.auth).send({ recipientId: b.id }).expect(404);
    await request(server()).get(url).set(a.auth).expect(200);
  }, 30_000);

  it('persists text, deduplicates simultaneous retries and rejects conflicting or forged payloads', async () => {
    const a = await account();
    const b = await account();
    const opened = await request(server()).post(endpoint).set(a.auth).send({ recipientId: b.id }).expect(200);
    const cid = opened.body.id as string;
    const url = endpoint + '/' + cid + '/messages';
    const payload = { clientMessageId: randomUUID(), body: ' Hello ' };
    const [one, two] = await Promise.all([
      request(server()).post(url).set(a.auth).send(payload).expect(200),
      request(server()).post(url).set(a.auth).send(payload).expect(200),
    ]);
    expect(one.body.id).toBe(two.body.id);
    expect(one.body.senderId).toBe(a.id);
    expect(one.body.body).toBe('Hello');
    expect(one.body.readAt).toBeNull();
    expect(await prisma.message.count({ where: { conversationId: cid } })).toBe(1);
    const updated = await prisma.conversation.findUniqueOrThrow({ where: { id: cid } });
    expect(updated.updatedAt.toISOString()).toBe(one.body.createdAt);
    await request(server()).post(url).set(a.auth).send({ ...payload, body: 'Different' }).expect(409);
    await request(server()).post(url).set(a.auth).send({ ...payload, senderId: b.id }).expect(400);
    await request(server()).post(url).set(a.auth).send({ ...payload, body: '   ' }).expect(400);
    await request(server()).post(url).set(a.auth).send({ ...payload, body: 'x'.repeat(2001) }).expect(400);
    await request(server()).post(url).set(b.auth).send({ clientMessageId: randomUUID(), body: 'Reply' }).expect(200);
    const history = await request(server()).get(url).set(b.auth).expect(200);
    expect(history.body.messages.map((m: { body: string }) => m.body)).toEqual(['Reply', 'Hello']);
    expect(history.body.messages.every((m: { readAt: unknown }) => m.readAt === null)).toBe(true);
  }, 30_000);

  it('paginates tied timestamps without duplicates and rejects a cursor from another conversation', async () => {
    const a = await account();
    const b = await account();
    const c = await account();
    const opened = await request(server()).post(endpoint).set(a.auth).send({ recipientId: b.id }).expect(200);
    const other = await request(server()).post(endpoint).set(a.auth).send({ recipientId: c.id }).expect(200);
    const cid = opened.body.id as string;
    const url = endpoint + '/' + cid + '/messages';
    const otherUrl = endpoint + '/' + other.body.id + '/messages';
    const ids: string[] = [];
    const tied = new Date();
    for (let i = 0; i < 5; i++) {
      const m = await prisma.message.create({ data: {
        conversationId: cid, senderId: a.id, clientMessageId: randomUUID(), body: 'Message ' + i, createdAt: tied,
      } });
      ids.push(m.id);
    }
    const all: string[] = [];
    let cursor: string | null = null;
    do {
      const page = await request(server()).get(url).set(b.auth)
        .query({ limit: 2, ...(cursor ? { before: cursor } : {}) }).expect(200);
      all.push(...page.body.messages.map((m: { id: string }) => m.id));
      cursor = page.body.nextCursor;
    } while (cursor && all.length < 10);
    expect(all).toEqual(ids.sort().reverse());
    const foreign = await request(server()).post(otherUrl).set(a.auth).send({ clientMessageId: randomUUID(), body: 'Other' }).expect(200);
    await request(server()).get(url).set(a.auth).query({ before: foreign.body.id }).expect(400);
    await request(server()).get(url).set(a.auth).query({ limit: 101 }).expect(400);
  }, 30_000);

  it('protects message reads and sends, preserves history on suspension and cascades on account deletion', async () => {
    const a = await account();
    const b = await account();
    const owner = await account('OWNER');
    const opened = await request(server()).post(endpoint).set(a.auth).send({ recipientId: b.id }).expect(200);
    const cid = opened.body.id as string;
    const url = endpoint + '/' + cid + '/messages';
    const payload = { clientMessageId: randomUUID(), body: 'Private message' };
    await request(server()).post(url).set(a.auth).send(payload).expect(200);
    await request(server()).get(url).set(owner.auth).expect(404);
    await request(server()).post(url).set(owner.auth).send(payload).expect(404);
    await prisma.user.update({ where: { id: b.id }, data: { status: 'SUSPENDED' } });
    await request(server()).post(url).set(a.auth).send({ ...payload, clientMessageId: randomUUID() }).expect(403);
    await request(server()).get(url).set(a.auth).expect(200);
    await request(server()).get(url).set(b.auth).expect(401);
    await prisma.user.delete({ where: { id: b.id } });
    expect(await prisma.conversation.count({ where: { id: cid } })).toBe(0);
    expect(await prisma.message.count({ where: { conversationId: cid } })).toBe(0);
    await request(server()).get(url).set(a.auth).expect(404);
  }, 30_000);

  it('shows only nonempty participant conversations and counts all incoming unread messages', async () => {
    const a = await account();
    const b = await account();
    const c = await account();
    const other = await account('OWNER');
    const ab = (await request(server()).post(endpoint).set(a.auth).send({ recipientId: b.id }).expect(200)).body.id as string;
    const ac = (await request(server()).post(endpoint).set(a.auth).send({ recipientId: c.id }).expect(200)).body.id as string;
    const send = (id: string, auth: { Authorization: string }, body: string) =>
      request(server()).post(endpoint + '/' + id + '/messages').set(auth).send({ clientMessageId: randomUUID(), body }).expect(200);
    expect((await request(server()).get(endpoint).set(a.auth).expect(200)).body.conversations).toEqual([]);
    await send(ab, b.auth, 'Incoming 1');
    await send(ab, a.auth, 'Outgoing');
    const last = await send(ab, b.auth, 'Incoming 2');
    const inbox = await request(server()).get(endpoint).set(a.auth).expect(200);
    expect(inbox.body.conversations).toHaveLength(1);
    expect(inbox.body.conversations[0]).toMatchObject({ id: ab, unreadCount: 2, lastMessage: { id: last.body.id } });
    await send(ac, c.auth, 'Incoming 3');
    const paged = await request(server()).get(endpoint).set(a.auth).query({ limit: 1 }).expect(200);
    expect(paged.body.conversations).toHaveLength(1);
    expect(paged.body.hasMore).toBe(true);
    const second = await request(server()).get(endpoint).set(a.auth).query({ limit: 1, before: paged.body.nextCursor }).expect(200);
    expect(second.body.hasMore).toBe(false);
    expect(new Set([paged.body.conversations[0].id, second.body.conversations[0].id])).toEqual(new Set([ab, ac]));
    expect((await request(server()).get(endpoint + '/unread-count').set(a.auth).expect(200)).body).toEqual({ unreadCount: 3 });
    expect((await request(server()).get(endpoint + '/unread-count').set(b.auth).expect(200)).body).toEqual({ unreadCount: 1 });
    expect((await request(server()).get(endpoint).set(other.auth).expect(200)).body.conversations).toEqual([]);
    expect((await request(server()).get(endpoint + '/unread-count').set(other.auth).expect(200)).body).toEqual({ unreadCount: 0 });
    await request(server()).get(endpoint).set(other.auth).query({ before: ab }).expect(400);
    await request(server()).get(endpoint + '/unread-count').expect(401);
  }, 30_000);

  it('acknowledges selected incoming messages only, preserves timestamps on retry and leaves unseen messages unread', async () => {
    const a = await account();
    const b = await account();
    const c = await account();
    const ab = (await request(server()).post(endpoint).set(a.auth).send({ recipientId: b.id }).expect(200)).body.id as string;
    const ac = (await request(server()).post(endpoint).set(a.auth).send({ recipientId: c.id }).expect(200)).body.id as string;
    const send = async (id: string, auth: { Authorization: string }, body: string) =>
      (await request(server()).post(endpoint + '/' + id + '/messages').set(auth).send({ clientMessageId: randomUUID(), body }).expect(200)).body.id as string;
    const incoming = await send(ab, b.auth, 'Visible');
    const own = await send(ab, a.auth, 'Own');
    const foreign = await send(ac, c.auth, 'Other chat');
    await request(server()).get(endpoint + '/' + ab + '/messages').set(a.auth).expect(200);
    const unseen = await send(ab, b.auth, 'New after loading');
    const before = await prisma.conversation.findUniqueOrThrow({ where: { id: ab } });
    const url = endpoint + '/' + ab + '/read';
    await request(server()).post(url).set(c.auth).send({ messageIds: [incoming] }).expect(404);
    await request(server()).post(url).set(a.auth).send({ messageIds: [] }).expect(400);
    await request(server()).post(url).set(a.auth).send({ messageIds: ['bad-id'] }).expect(400);
    await request(server()).post(url).set(a.auth).send({ messageIds: [incoming, own, foreign] }).expect(200, { updatedCount: 1 });
    const read = await prisma.message.findUniqueOrThrow({ where: { id: incoming } });
    expect(read.readAt).not.toBeNull();
    await request(server()).post(url).set(a.auth).send({ messageIds: [incoming] }).expect(200, { updatedCount: 0 });
    expect((await prisma.message.findUniqueOrThrow({ where: { id: incoming } })).readAt).toEqual(read.readAt);
    expect(await prisma.message.count({ where: { id: { in: [own, foreign, unseen] }, readAt: null } })).toBe(3);
    expect((await prisma.conversation.findUniqueOrThrow({ where: { id: ab } })).updatedAt).toEqual(before.updatedAt);
    const history = await request(server()).get(endpoint + '/' + ab + '/messages').set(b.auth).expect(200);
    expect(history.body.messages.find((m: { id: string }) => m.id === incoming).readAt).toBe(read.readAt!.toISOString());
    expect((await request(server()).get(endpoint + '/unread-count').set(a.auth).expect(200)).body).toEqual({ unreadCount: 2 });
  }, 30_000);
});
