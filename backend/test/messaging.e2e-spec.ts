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
    expect(one.body.participantOne).toEqual({ id: participantOneId, name: 'Messaging Test', avatarUrl: null });
    expect(one.body.participantTwo).toEqual({ id: participantTwoId, name: 'Messaging Test', avatarUrl: null });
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

  it('shares a third-party listing with an optional caption, deduplicates and refreshes public cards', async () => {
    const a = await account();
    const b = await account();
    const seller = await account();
    const listing = await prisma.marketplaceListing.create({ data: {
      sellerId: seller.id, title: 'ESP32 test listing', description: 'Test listing',
      priceIls: 35, quantityAvailable: 1, itemCondition: 'used',
      status: 'APPROVED', imageFiles: ['test.webp'],
    } });
    try {
      const cid = (await request(server()).post(endpoint).set(a.auth)
        .send({ recipientId: b.id }).expect(200)).body.id as string;
      const url = endpoint + '/' + cid + '/share-listing';
      const payload = { clientMessageId: randomUUID(), listingId: listing.id, body: '  Check this  ' };
      const [one, two] = await Promise.all([
        request(server()).post(url).set(a.auth).send(payload).expect(200),
        request(server()).post(url).set(a.auth).send(payload).expect(200),
      ]);
      expect(one.body.id).toBe(two.body.id);
      expect(one.body).toMatchObject({ type: 'LISTING', body: 'Check this', senderId: a.id,
        listing: { id: listing.id, title: listing.title, priceIls: '35',
          imageUrl: '/marketplace/' + listing.id + '/images/test.webp' } });
      expect(one.body).not.toHaveProperty('listingId');
      expect(await prisma.message.count({ where: { conversationId: cid } })).toBe(1);
      await request(server()).post(url).set(a.auth).send({ ...payload, body: 'Changed' }).expect(409);
      await request(server()).post(endpoint + '/' + cid + '/messages').set(a.auth)
        .send({ clientMessageId: payload.clientMessageId, body: 'Check this' }).expect(409);
      await request(server()).post(url).set(seller.auth).send(payload).expect(404);
      const historyUrl = endpoint + '/' + cid + '/messages';
      await prisma.marketplaceListing.update({ where: { id: listing.id }, data: { priceIls: 40 } });
      const history = await request(server()).get(historyUrl).set(b.auth).expect(200);
      expect(history.body.messages[0].listing.priceIls).toBe('40');
      const inbox = await request(server()).get(endpoint).set(b.auth).expect(200);
      expect(inbox.body.conversations[0].lastMessage.listing.priceIls).toBe('40');

      await prisma.marketplaceListing.update({ where: { id: listing.id }, data: { status: 'PENDING', title: 'Private changed title' } });
      const hidden = await request(server()).get(historyUrl).set(b.auth).expect(200);
      expect(hidden.body.messages[0]).toMatchObject({ id: one.body.id, listing: null, body: 'Check this' });
      expect(JSON.stringify(hidden.body)).not.toContain('Private changed title');
      const hiddenInbox = await request(server()).get(endpoint).set(b.auth).expect(200);
      expect(hiddenInbox.body.conversations[0].lastMessage.listing).toBeNull();
      const retry = await request(server()).post(url).set(a.auth).send(payload).expect(200);
      expect(retry.body).toMatchObject({ id: one.body.id, listing: null });
      await request(server()).post(url).set(a.auth)
        .send({ ...payload, clientMessageId: randomUUID() }).expect(404);

      await prisma.marketplaceListing.delete({ where: { id: listing.id } });
      const deleted = await request(server()).get(historyUrl).set(a.auth).expect(200);
      expect(deleted.body.messages[0]).toMatchObject({ id: one.body.id, type: 'LISTING', listing: null });
      await request(server()).post(url).set(a.auth).send(payload).expect(409);
      await request(server()).post(historyUrl).set(b.auth)
        .send({ clientMessageId: randomUUID(), body: 'Thanks' }).expect(200);
      expect(await prisma.message.count({ where: { conversationId: cid } })).toBe(2);
    } finally {
      await prisma.marketplaceListing.deleteMany({ where: { id: listing.id } });
    }
  }, 30_000);

  it('rejects invalid or unavailable listing shares and allows a caption-free public share', async () => {
    const a = await account();
    const b = await account();
    const listing = await prisma.marketplaceListing.create({ data: {
      sellerId: b.id, title: 'Arduino test listing', description: 'Test listing',
      priceIls: 20, quantityAvailable: 1, itemCondition: 'used', status: 'APPROVED',
    } });
    try {
      const cid = (await request(server()).post(endpoint).set(a.auth)
        .send({ recipientId: b.id }).expect(200)).body.id as string;
      const url = endpoint + '/' + cid + '/share-listing';
      const payload = { listingId: listing.id, clientMessageId: randomUUID() };
      await request(server()).post(url).send(payload).expect(401);
      await request(server()).post(url).set(a.auth).send({ ...payload, listingId: 'bad' }).expect(400);
      await request(server()).post(url).set(a.auth).send({ ...payload, title: 'Forged' }).expect(400);
      await request(server()).post(url).set(a.auth).send({ ...payload, body: 'x'.repeat(2001) }).expect(400);
      await prisma.marketplaceListing.update({ where: { id: listing.id }, data: { availability: 'SOLD' } });
      await request(server()).post(url).set(a.auth).send(payload).expect(404);
      await prisma.marketplaceListing.update({ where: { id: listing.id }, data: { availability: 'AVAILABLE' } });
      const sent = await request(server()).post(url).set(a.auth).send(payload).expect(200);
      expect(sent.body).toMatchObject({ body: '', type: 'LISTING', listing: { id: listing.id, imageUrl: null } });
    } finally {
      await prisma.marketplaceListing.deleteMany({ where: { id: listing.id } });
    }
  }, 30_000);

  it('returns public versioned avatar paths without internal photo data and hides suspended photos', async () => {
    const a = await account();
    const b = await account();
    const version = randomUUID();
    await prisma.profilePhoto.create({ data: {
      userId: b.id, kind: 'AVATAR', version, bytes: new Uint8Array([1, 2, 3]),
    } });
    const opened = await request(server()).post(endpoint).set(a.auth)
      .send({ recipientId: b.id }).expect(200);
    const url = endpoint + '/' + opened.body.id;
    const other = (body: any) => [body.participantOne, body.participantTwo].find(p => p.id === b.id);
    expect(other(opened.body)).toEqual({
      id: b.id, name: 'Messaging Test', avatarUrl: '/profiles/' + b.id + '/photos/avatar/' + version,
    });
    await request(server()).post(url + '/messages').set(a.auth)
      .send({ clientMessageId: randomUUID(), body: 'Hello' }).expect(200);
    const inbox = await request(server()).get(endpoint).set(a.auth).expect(200);
    expect(other(inbox.body.conversations[0]).avatarUrl).toBe('/profiles/' + b.id + '/photos/avatar/' + version);
    await prisma.user.update({ where: { id: b.id }, data: { status: 'SUSPENDED' } });
    const detail = await request(server()).get(url).set(a.auth).expect(200);
    expect(other(detail.body)).toEqual({ id: b.id, name: 'Messaging Test', avatarUrl: null });
  }, 30_000);

  it('searches eligible members by name without exposing private account fields', async () => {
    const a = await account();
    const b = await account();
    const blocked = await account();
    const unverified = await account('USER', false);
    const prefix = 'ظSearch-' + randomUUID();
    await prisma.user.updateMany({
      where: { id: { in: [a.id, b.id, blocked.id, unverified.id] } }, data: { name: prefix },
    });
    await prisma.user.update({ where: { id: blocked.id }, data: { status: 'SUSPENDED' } });
    const url = endpoint + '/recipients';
    await request(server()).get(url).query({ q: prefix }).expect(401);
    await request(server()).get(url).set(unverified.auth).query({ q: prefix }).expect(403);
    await request(server()).get(url).set(a.auth).query({ q: '' }).expect(400);
    await request(server()).get(url).set(a.auth).query({ q: '   ' }).expect(400);
    await request(server()).get(url).set(a.auth).query({ q: 'x'.repeat(81) }).expect(400);
    const single = await request(server()).get(url).set(a.auth).query({ q: 'ظ' }).expect(200);
    expect(single.body.items.length).toBeLessThanOrEqual(20);
    expect(single.body.items).toContainEqual({ id: b.id, name: prefix, avatarUrl: null });
    expect(single.body.items.map((member: { id: string }) => member.id)).not.toContain(a.id);
    const result = await request(server()).get(url).set(a.auth).query({ q: prefix.toUpperCase() }).expect(200);
    expect(result.body.items).toEqual([{ id: b.id, name: prefix, avatarUrl: null }]);
    const wildcard = await request(server()).get(url).set(a.auth).query({ q: '%%' }).expect(200);
    expect(wildcard.body.items).not.toContainEqual(expect.objectContaining({ id: b.id }));
  }, 30_000);
});
