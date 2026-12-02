import { randomBytes, randomUUID } from 'node:crypto';
import { Test } from '@nestjs/testing';
import { INestApplication, ValidationPipe } from '@nestjs/common';
import request from 'supertest';
import type { App } from 'supertest/types.js';
import * as argon2 from 'argon2';
import { AppModule } from '../src/app.module.js';
import { PrismaService } from '../src/prisma/prisma.service.js';
import { MailService } from '../src/mail/mail.service.js';

describe('Password recovery (HTTP and disposable PostgreSQL)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  const originalSecret = process.env.OTP_HMAC_SECRET;
  const ids: string[] = [];
  const deliveries: { email: string; code: string }[] = [];
  const oldPassword = 'Original123';
  const newPassword = 'Recovery456';

  beforeAll(async () => {
    process.env.OTP_HMAC_SECRET = randomBytes(32).toString('hex');
    const fixture = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(MailService).useValue({
        assertReady: () => undefined,
        sendPasswordResetEmail: async (email: string, code: string) => { deliveries.push({ email, code }); },
        sendVerificationEmail: async (email: string, code: string) => { deliveries.push({ email, code }); },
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

  const server = () => app.getHttpServer();
  const reset = (email: string) => request(server()).post('/auth/password-reset/request').send({ email });
  const complete = (verificationId: string, code: string, password = newPassword) =>
    request(server()).post('/auth/password-reset/complete').send({ verificationId, code, newPassword: password });
  const login = (email: string, password = oldPassword) =>
    request(server()).post('/auth/login').send({ email, password });

  async function register(verified = true) {
    const email = 'reset-' + randomUUID() + '@example.com';
    const result = await request(server()).post('/auth/register')
      .send({ email, password: oldPassword, name: 'Recovery Test' }).expect(201);
    const id = result.body.user.id as string;
    ids.push(id);
    if (verified) await prisma.user.update({ where: { id }, data: { emailVerifiedAt: new Date() } });
    return { id, email };
  }

  async function age(id: string, expired = false) {
    await prisma.authVerification.update({ where: { id }, data: {
      createdAt: new Date(Date.now() - (expired ? 660_000 : 61_000)),
      ...(expired ? { expiresAt: new Date(Date.now() - 60_000) } : {}),
    } });
  }

  it('uses a generic response for unknown and unverified accounts without sending mail', async () => {
    const user = await register(false);
    const count = deliveries.length;
    const unknown = await reset('missing-' + randomUUID() + '@example.com').expect(200);
    const unverified = await reset(user.email).expect(200);
    expect(unknown.body.message).toBe(unverified.body.message);
    expect(Object.keys(unknown.body).sort()).toEqual(['message', 'verificationId']);
    expect(Object.keys(unverified.body).sort()).toEqual(['message', 'verificationId']);
    expect(deliveries).toHaveLength(count);
    expect(await prisma.authVerification.count({ where: { userId: user.id, purpose: 'PASSWORD_RESET' } })).toBe(0);
    await complete(unknown.body.verificationId, '012345').expect(400);

    const signed = await login(user.email).expect(201);
    const verification = await request(server()).post('/auth/verification/send')
      .set({ Authorization: 'Bearer ' + signed.body.accessToken }).expect(200);
    const code = deliveries.at(-1)!.code;
    await complete(verification.body.verificationId, code).expect(400);
    expect((await prisma.authVerification.findUniqueOrThrow({ where: { id: verification.body.verificationId } })).attempts).toBe(0);
  }, 30_000);

  it('enforces attempts, expiry and one-time use, then revokes old sessions', async () => {
    const { id, email } = await register();
    const signed = await login(email).expect(201);
    const oldAuth = { Authorization: 'Bearer ' + signed.body.accessToken };
    const first = await reset(email).expect(200);
    const firstId = first.body.verificationId as string;
    const firstCode = deliveries.at(-1)!.code;
    expect(deliveries.at(-1)!.email).toBe(email);
    expect(first.body).not.toHaveProperty('code');
    const count = deliveries.length;
    const limited = await reset(email).expect(200);
    expect(limited.body.message).toBe(first.body.message);
    expect(deliveries).toHaveLength(count);
    const wrong = firstCode === '000000' ? '000001' : '000000';
    for (let i = 0; i < 5; i++) await complete(firstId, wrong).expect(400);
    await complete(firstId, firstCode).expect(400);
    const locked = await prisma.authVerification.findUniqueOrThrow({ where: { id: firstId } });
    expect(locked.attempts).toBe(5);
    expect(locked.codeHash).not.toBe(firstCode);

    await age(firstId);
    const second = await reset(email).expect(200);
    const secondId = second.body.verificationId as string;
    const secondCode = deliveries.at(-1)!.code;
    expect((await prisma.authVerification.findUniqueOrThrow({ where: { id: firstId } })).revokedAt).not.toBeNull();
    await age(secondId, true);
    await complete(secondId, secondCode).expect(400);

    const third = await reset(email).expect(200);
    const thirdId = third.body.verificationId as string;
    const thirdCode = deliveries.at(-1)!.code;
    // Two valid simultaneous attempts must not both consume the challenge.
    const outcomes = await Promise.all([complete(thirdId, thirdCode), complete(thirdId, thirdCode)]);
    expect(outcomes.map(r => r.status).sort()).toEqual([200, 400]);
    const user = await prisma.user.findUniqueOrThrow({ where: { id } });
    expect(await argon2.verify(user.passwordHash, newPassword)).toBe(true);
    expect(user.emailVerifiedAt).not.toBeNull();
    expect((await prisma.authVerification.findUniqueOrThrow({ where: { id: thirdId } })).usedAt).not.toBeNull();
    await complete(thirdId, thirdCode).expect(400);
    await request(server()).get('/auth/me').set(oldAuth).expect(401);
    await login(email).expect(401);
    await login(email, newPassword).expect(201);
  }, 30_000);

  it('invalidates an outstanding reset code after authenticated password change', async () => {
    const { id, email } = await register();
    const signed = await login(email).expect(201);
    const auth = { Authorization: 'Bearer ' + signed.body.accessToken };
    const challenge = await reset(email).expect(200);
    const code = deliveries.at(-1)!.code;
    await request(server()).patch('/auth/password').set(auth)
      .send({ currentPassword: oldPassword, newPassword }).expect(200);
    await complete(challenge.body.verificationId, code, 'Another789').expect(400);
    const user = await prisma.user.findUniqueOrThrow({ where: { id } });
    expect(await argon2.verify(user.passwordHash, newPassword)).toBe(true);
    expect((await prisma.authVerification.findUniqueOrThrow({ where: { id: challenge.body.verificationId } })).revokedAt).not.toBeNull();
  }, 30_000);
});
