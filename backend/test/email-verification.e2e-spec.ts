import { randomBytes, randomUUID } from 'node:crypto';
import { Test } from '@nestjs/testing';
import { INestApplication, ValidationPipe } from '@nestjs/common';
import request from 'supertest';
import type { App } from 'supertest/types.js';
import { AppModule } from '../src/app.module.js';
import { PrismaService } from '../src/prisma/prisma.service.js';
import { MailService } from '../src/mail/mail.service.js';

// The E2E config requires a disposable local database. Never send real mail.
describe('Mandatory email verification (HTTP and PostgreSQL)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  const deliveries: { to: string; code: string }[] = [];
  const ids: string[] = [];
  const originalSecret = process.env.OTP_HMAC_SECRET;
  const password = 'VerificationTest123';

  beforeAll(async () => {
    process.env.OTP_HMAC_SECRET = randomBytes(32).toString('hex');
    const fixture = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(MailService).useValue({
        assertReady: () => undefined,
        sendVerificationEmail: async (to: string, code: string) => {
          deliveries.push({ to, code });
        },
      }).compile();
    app = fixture.createNestApplication();
    app.useGlobalPipes(new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true, transform: true }));
    await app.init();
    prisma = app.get(PrismaService);
  }, 30_000);

  afterAll(async () => {
    try {
      if (prisma && ids.length) await prisma.user.deleteMany({ where: { id: { in: ids } } });
    } finally {
      await app?.close();
      if (originalSecret === undefined) delete process.env.OTP_HMAC_SECRET;
      else process.env.OTP_HMAC_SECRET = originalSecret;
    }
  }, 30_000);

  async function register(email: string) {
    const result = await request(app.getHttpServer()).post('/auth/register')
      .send({ name: 'Verification Test', email, password }).expect(201);
    const id = result.body.user.id as string;
    ids.push(id);
    return id;
  }

  async function login(email: string) {
    const result = await request(app.getHttpServer()).post('/auth/login')
      .send({ email, password }).expect(201);
    return { Authorization: 'Bearer ' + result.body.accessToken };
  }

  function confirm(auth: { Authorization: string }, verificationId: string, code: string) {
    return request(app.getHttpServer()).post('/auth/verification/confirm')
      .set(auth).send({ verificationId, code });
  }

  async function ageChallenge(id: string, expired = false) {
    await prisma.authVerification.update({
      where: { id },
      data: {
        createdAt: new Date(Date.now() - (expired ? 660_000 : 61_000)),
        ...(expired ? { expiresAt: new Date(Date.now() - 60_000) } : {}),
      },
    });
  }

  it('denies protected APIs until verification, enforces expiry, attempts and one-time use', async () => {
    const email = 'verify-' + randomUUID() + '@example.com';
    const id = await register(email);
    const server = app.getHttpServer();
    const auth = await login(email);
    await request(server).get('/auth/me').set(auth).expect(200);
    const initial = await request(server).get('/auth/verification/status').set(auth).expect(200);
    expect(initial.body.verified).toBe(false);
    const denied = await request(server).get('/favorites').set(auth).expect(403);
    expect(denied.body.code).toBe('EMAIL_VERIFICATION_REQUIRED');
    await request(server).get('/profiles/me').set(auth).expect(403);
    await request(server).get('/marketplace/mine').set(auth).expect(403);
    await request(server).post('/marketplace').set(auth).send({}).expect(403);
    await request(server).get('/administration/audit').set(auth).expect(403);
    await request(server).get('/catalog/components').expect(200);

    const send = () => request(server).post('/auth/verification/send').set(auth);
    const first = await send().expect(200);
    const firstId = first.body.verificationId as string;
    const firstCode = deliveries.at(-1)!.code;
    expect(deliveries.at(-1)!.to).toBe(email);
    expect(first.body).not.toHaveProperty('code');
    expect(first.body).not.toHaveProperty('codeHash');
    await send().expect(429);
    const wrong = firstCode === '000000' ? '000001' : '000000';
    for (let i = 0; i < 4; i++) await confirm(auth, firstId, wrong).expect(400);
    await confirm(auth, firstId, wrong).expect(429);
    await confirm(auth, firstId, firstCode).expect(429);
    const locked = await prisma.authVerification.findUniqueOrThrow({ where: { id: firstId } });
    expect(locked.attempts).toBe(5);
    expect(locked.codeHash).not.toBe(firstCode);
    expect(locked.usedAt).toBeNull();

    await ageChallenge(firstId);
    const second = await send().expect(200);
    const secondId = second.body.verificationId as string;
    const secondCode = deliveries.at(-1)!.code;
    await confirm(auth, firstId, firstCode).expect(400);
    expect((await prisma.authVerification.findUniqueOrThrow({ where: { id: firstId } })).revokedAt).not.toBeNull();
    await ageChallenge(secondId, true);
    const expired = await confirm(auth, secondId, secondCode).expect(400);
    expect(expired.body.code).toBe('VERIFICATION_EXPIRED');

    const third = await send().expect(200);
    const thirdId = third.body.verificationId as string;
    const thirdCode = deliveries.at(-1)!.code;
    await confirm(auth, secondId, secondCode).expect(400);
    await confirm(auth, thirdId, thirdCode).expect(200);
    expect((await prisma.user.findUniqueOrThrow({ where: { id } })).emailVerifiedAt).not.toBeNull();
    expect((await prisma.authVerification.findUniqueOrThrow({ where: { id: thirdId } })).usedAt).not.toBeNull();
    await request(server).get('/auth/me').set(auth).expect(401);
    const fresh = await login(email);
    await request(server).get('/favorites').set(fresh).expect(200);
    await confirm(fresh, thirdId, thirdCode).expect(409);
    await request(server).post('/auth/verification/send').set(fresh).expect(409);
    await request(server).get('/administration/audit').set(fresh).expect(403);
  }, 30_000);

  it('invalidates the old challenge and session when correcting an unverified email', async () => {
    const oldEmail = 'old-' + randomUUID() + '@example.com';
    const newEmail = 'new-' + randomUUID() + '@example.com';
    const id = await register(oldEmail);
    const server = app.getHttpServer();
    const auth = await login(oldEmail);
    const challenge = await request(server).post('/auth/verification/send').set(auth).expect(200);
    const oldCode = deliveries.at(-1)!.code;
    const change = (pass: string) => request(server).post('/auth/verification/change-email')
      .set(auth).send({ email: newEmail, password: pass });
    await change('incorrect').expect(403);
    await change(password).expect(200);
    const account = await prisma.user.findUniqueOrThrow({ where: { id } });
    expect(account.email).toBe(newEmail);
    expect(account.emailVerifiedAt).toBeNull();
    await request(server).get('/auth/me').set(auth).expect(401);
    await request(server).post('/auth/login').send({ email: oldEmail, password }).expect(401);
    const fresh = await login(newEmail);
    await confirm(fresh, challenge.body.verificationId, oldCode).expect(400);
    await request(server).post('/auth/verification/send').set(fresh).expect(429);
    await ageChallenge(challenge.body.verificationId);
    const sent = await request(server).post('/auth/verification/send').set(fresh).expect(200);
    expect(deliveries.at(-1)!.to).toBe(newEmail);
    await confirm(fresh, sent.body.verificationId, deliveries.at(-1)!.code).expect(200);
    expect((await prisma.user.findUniqueOrThrow({ where: { id } })).emailVerifiedAt).not.toBeNull();
  }, 30_000);
});
