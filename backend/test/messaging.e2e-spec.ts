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
});
