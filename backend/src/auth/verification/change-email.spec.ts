import { describe, expect, it, vi } from 'vitest';
import * as argon2 from 'argon2';
import { VerificationService } from './verification.service.js';
import { PrismaService } from '../../prisma/prisma.service.js';

vi.mock('argon2', () => ({ verify: vi.fn(async (_hash: string, password: string) => password === 'test-password') }));
const userId = 'e4d4ed58-50c4-496c-b0d5-b52312ae5b88';
const account = { email: 'old@example.com', emailVerifiedAt: null, role: 'USER', status: 'ACTIVE', tokenVersion: 2, passwordHash: 'hash' };

function fixture() {
  const tx = {
    $queryRaw: vi.fn().mockResolvedValue([{ id: userId }]),
    user: { findUnique: vi.fn().mockResolvedValue(account), update: vi.fn().mockResolvedValue({}) },
    authVerification: { updateMany: vi.fn().mockResolvedValue({ count: 1 }) },
  };
  const prisma = {
    user: { findUnique: vi.fn().mockResolvedValue(account) },
    $transaction: async (work: (value: typeof tx) => Promise<unknown>) => work(tx),
  };
  return { tx, prisma, service: new VerificationService(prisma as unknown as PrismaService) };
}

describe('Unverified email correction', () => {
  it('requires the password, normalizes the email, revokes codes and invalidates sessions', async () => {
    const { service, tx } = fixture();
    expect(await service.changeUnverifiedEmail(userId, 'NEW@example.com', 'test-password')).toEqual({ changed: true, email: 'new@example.com' });
    expect(argon2.verify).toHaveBeenCalledWith('hash', 'test-password');
    expect(tx.$queryRaw).toHaveBeenCalledOnce();
    expect(tx.authVerification.updateMany).toHaveBeenCalledWith({
      where: { userId, purpose: 'EMAIL_VERIFICATION', usedAt: null, revokedAt: null },
      data: { revokedAt: expect.any(Date) },
    });
    expect(tx.user.update).toHaveBeenCalledWith({ where: { id: userId }, data: { email: 'new@example.com', tokenVersion: { increment: 1 } } });
  });

  it('rejects an incorrect password without changing account or codes', async () => {
    const { service, tx } = fixture();
    await expect(service.changeUnverifiedEmail(userId, 'new@example.com', 'wrong')).rejects.toMatchObject({ status: 403 });
    expect(tx.user.update).not.toHaveBeenCalled();
    expect(tx.authVerification.updateMany).not.toHaveBeenCalled();
  });

  it('rejects verified, privileged and suspended accounts', async () => {
    const { service, prisma, tx } = fixture();
    for (const user of [{ ...account, emailVerifiedAt: new Date() }, { ...account, role: 'OWNER' }, { ...account, role: 'ADMIN' }, { ...account, status: 'SUSPENDED' }]) {
      prisma.user.findUnique.mockResolvedValue(user as typeof account);
      await expect(service.changeUnverifiedEmail(userId, 'new@example.com', 'test-password')).rejects.toMatchObject({ status: 409 });
    }
    expect(tx.user.update).not.toHaveBeenCalled();
  });

  it('rejects a concurrent verification or session change', async () => {
    const { service, tx } = fixture();
    tx.user.findUnique.mockResolvedValue({ ...account, tokenVersion: 3 });
    await expect(service.changeUnverifiedEmail(userId, 'new@example.com', 'test-password')).rejects.toMatchObject({ status: 409 });
    expect(tx.authVerification.updateMany).not.toHaveBeenCalled();
  });

  it('rejects the same normalized address', async () => {
    const { service, tx } = fixture();
    await expect(service.changeUnverifiedEmail(userId, 'OLD@example.com', 'test-password')).rejects.toMatchObject({ status: 400 });
    expect(tx.user.update).not.toHaveBeenCalled();
  });
});
