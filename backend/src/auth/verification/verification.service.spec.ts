import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { VerificationService } from './verification.service.js';
import { PrismaService } from '../../prisma/prisma.service.js';
import { hashOtp } from './otp.utils.js';

const userId = 'e4d4ed58-50c4-496c-b0d5-b52312ae5b88';
const verificationId = 'ad27e7df-33b4-4dc6-8a95-e5c7628167c3';
const secret = Buffer.alloc(32, 42);
const now = new Date('2026-11-30T12:00:00Z');
const context = { verificationId, userId, purpose: 'EMAIL_VERIFICATION' } as const;

function fixture() {
  const tx = {
    $queryRaw: vi.fn().mockResolvedValue([{ id: userId }]),
    user: {
      findUnique: vi.fn().mockResolvedValue({ email: 'student@example.com', emailVerifiedAt: null, status: 'ACTIVE' }),
      update: vi.fn().mockResolvedValue({}),
    },
    authVerification: {
      findFirst: vi.fn().mockResolvedValue(null),
      count: vi.fn().mockResolvedValue(0),
      updateMany: vi.fn().mockResolvedValue({ count: 1 }),
      create: vi.fn().mockResolvedValue({}),
      update: vi.fn().mockResolvedValue({}),
    },
  };
  const prisma = {
    $transaction: async (work: (value: typeof tx) => Promise<unknown>) => work(tx),
  } as unknown as PrismaService;
  const service = new VerificationService(prisma);
  const challenge = {
    id: verificationId,
    userId,
    purpose: context.purpose,
    codeHash: hashOtp('012345', context, secret),
    expiresAt: new Date(now.getTime() + 600_000),
    createdAt: now,
    attempts: 0,
    usedAt: null,
    revokedAt: null,
  };
  return { service, tx, challenge };
}

describe('VerificationService', () => {
  beforeEach(() => {
    vi.useFakeTimers();
    vi.setSystemTime(now);
    vi.stubEnv('OTP_HMAC_SECRET', secret.toString('hex'));
  });
  afterEach(() => {
    vi.useRealTimers();
    vi.unstubAllEnvs();
  });

  it('issues a new challenge, revokes older codes and stores only a protected hash', async () => {
    const { service, tx } = fixture();
    const result = await service.issueEmail(userId);
    expect(result.status).toBe('issued');
    if (result.status !== 'issued') throw new Error('Expected issued challenge');
    expect(result.code).toMatch(/^\d{6}$/);
    expect(result.expiresAt.getTime() - now.getTime()).toBe(600_000);
    expect(tx.$queryRaw).toHaveBeenCalledOnce();
    expect(tx.authVerification.updateMany).toHaveBeenCalledWith({
      where: { userId, purpose: 'EMAIL_VERIFICATION', usedAt: null, revokedAt: null },
      data: { revokedAt: now },
    });
    expect(tx.authVerification.create).toHaveBeenCalledWith({
      data: {
        id: result.verificationId, userId, purpose: 'EMAIL_VERIFICATION',
        codeHash: hashOtp(result.code, { ...context, verificationId: result.verificationId }, secret),
        expiresAt: result.expiresAt, createdAt: now,
      },
    });
  });

  it('enforces the resend cooldown', async () => {
    const { service, tx } = fixture();
    tx.authVerification.findFirst.mockResolvedValue({ createdAt: new Date(now.getTime() - 59_000) });
    expect(await service.issueEmail(userId)).toEqual({ status: 'rate_limited' });
    expect(tx.authVerification.create).not.toHaveBeenCalled();
  });

  it('enforces the hourly issuance quota', async () => {
    const { service, tx } = fixture();
    tx.authVerification.count.mockResolvedValue(5);
    expect(await service.issueEmail(userId)).toEqual({ status: 'rate_limited' });
    expect(tx.authVerification.create).not.toHaveBeenCalled();
  });

  it('refuses to issue codes for verified, suspended or missing accounts', async () => {
    const { service, tx } = fixture();
    for (const user of [
      { emailVerifiedAt: now, status: 'ACTIVE' },
      { emailVerifiedAt: null, status: 'SUSPENDED' },
      null,
    ]) {
      tx.user.findUnique.mockResolvedValue(user);
      expect(await service.issueEmail(userId)).toEqual({ status: 'unavailable' });
    }
    expect(tx.authVerification.create).not.toHaveBeenCalled();
  });

  it('consumes the correct code and verifies the account in the same transaction', async () => {
    const { service, tx, challenge } = fixture();
    tx.authVerification.findFirst.mockResolvedValue(challenge);
    expect(await service.verifyEmail(userId, verificationId, '012345')).toEqual({ status: 'verified' });
    expect(tx.authVerification.findFirst).toHaveBeenCalledWith({
      where: { id: verificationId, userId, purpose: 'EMAIL_VERIFICATION' },
    });
    expect(tx.authVerification.update).toHaveBeenCalledWith({
      where: { id: verificationId }, data: { usedAt: now },
    });
    expect(tx.user.update).toHaveBeenCalledWith({
      where: { id: userId }, data: { emailVerifiedAt: now, tokenVersion: { increment: 1 } },
    });
  });

  it('records incorrect attempts without verifying the account', async () => {
    const { service, tx, challenge } = fixture();
    tx.authVerification.findFirst.mockResolvedValue(challenge);
    expect(await service.verifyEmail(userId, verificationId, '012346')).toEqual({ status: 'invalid' });
    expect(tx.authVerification.update).toHaveBeenCalledWith({
      where: { id: verificationId }, data: { attempts: { increment: 1 } },
    });
    expect(tx.user.update).not.toHaveBeenCalled();
  });

  it('locks a challenge after the fifth incorrect attempt', async () => {
    const { service, tx, challenge } = fixture();
    tx.authVerification.findFirst.mockResolvedValue({ ...challenge, attempts: 4 });
    expect(await service.verifyEmail(userId, verificationId, '012346')).toEqual({ status: 'locked' });
    tx.authVerification.findFirst.mockResolvedValue({ ...challenge, attempts: 5 });
    expect(await service.verifyEmail(userId, verificationId, '012345')).toEqual({ status: 'locked' });
    expect(tx.authVerification.update).toHaveBeenCalledOnce();
    expect(tx.user.update).not.toHaveBeenCalled();
  });

  it('rejects expired, consumed, revoked and missing challenges', async () => {
    const { service, tx, challenge } = fixture();
    tx.authVerification.findFirst.mockResolvedValue({ ...challenge, expiresAt: now });
    expect(await service.verifyEmail(userId, verificationId, '012345')).toEqual({ status: 'expired' });
    for (const record of [{ ...challenge, usedAt: now }, { ...challenge, revokedAt: now }, null]) {
      tx.authVerification.findFirst.mockResolvedValue(record);
      expect(await service.verifyEmail(userId, verificationId, '012345')).toEqual({ status: 'invalid' });
    }
    expect(tx.authVerification.update).not.toHaveBeenCalled();
    expect(tx.user.update).not.toHaveBeenCalled();
  });
});
