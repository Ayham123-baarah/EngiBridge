import { ExecutionContext, UnauthorizedException } from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { AuthController } from '../../auth.controller.js';
import { VerificationController } from '../../verification/verification.controller.js';
import { describe, expect, it, vi } from 'vitest';
import { JwtAuthGuard } from './jwt-auth.guard.js';
import { JwtService } from '@nestjs/jwt';
import { PrismaService } from '../../../prisma/prisma.service.js';

const userId = 'e4d4ed58-50c4-496c-b0d5-b52312ae5b88';

function createFixture(authorization?: string, handler: (...args: never[]) => unknown = () => undefined) {
  const request: {
    headers: { authorization?: string };
    user?: { sub: string; role: string };
  } = { headers: { authorization } };

  const verifyAsync = vi.fn();
  const findUnique = vi.fn();

  const guard = new JwtAuthGuard(
    { verifyAsync } as unknown as JwtService,
    { user: { findUnique } } as unknown as PrismaService,
    new Reflector(),
  );

  const context = {
    switchToHttp: () => ({ getRequest: () => request }),
    getHandler: () => handler,
  } as unknown as ExecutionContext;

  return { request, verifyAsync, findUnique, guard, context };
}

describe('JwtAuthGuard', () => {
  it('rejects requests missing Authorization', async () => {
    const { guard, context, verifyAsync } = createFixture();
    await expect(guard.canActivate(context)).rejects.toThrow('Missing access token');
    expect(verifyAsync).not.toHaveBeenCalled();
  });

  it('rejects an invalid token signature', async () => {
    const { guard, context, verifyAsync, findUnique } = createFixture('Bearer fake');
    verifyAsync.mockRejectedValue(new Error('Invalid signature'));
    await expect(guard.canActivate(context)).rejects.toThrow(UnauthorizedException);
    expect(findUnique).not.toHaveBeenCalled();
  });

  it('rejects deleted accounts', async () => {
    const { guard, context, verifyAsync, findUnique } = createFixture('Bearer valid');
    verifyAsync.mockResolvedValue({ sub: userId, role: 'OWNER', v: 0 });
    findUnique.mockResolvedValue(null);
    await expect(guard.canActivate(context)).rejects.toThrow('Account no longer exists');
  });

  it('rejects suspended accounts with a valid token', async () => {
    const { guard, context, verifyAsync, findUnique } = createFixture('Bearer valid');
    verifyAsync.mockResolvedValue({ sub: userId, role: 'OWNER', v: 0 });
    findUnique.mockResolvedValue({ id: userId, role: 'OWNER', status: 'SUSPENDED', tokenVersion: 0 });
    await expect(guard.canActivate(context)).rejects.toThrow('Account suspended');
  });

  it('rejects an old token after server-side logout', async () => {
    const { guard, context, verifyAsync, findUnique } = createFixture('Bearer valid');
    verifyAsync.mockResolvedValue({ sub: userId, v: 0 });
    findUnique.mockResolvedValue({ id: userId, role: 'USER', status: 'ACTIVE', tokenVersion: 1 });
    await expect(guard.canActivate(context)).rejects.toThrow('Session has been revoked');
  });

  it('denies unverified users on protected routes regardless of role', async () => {
    for (const role of ['USER', 'ADMIN', 'OWNER']) {
      const { guard, context, verifyAsync, findUnique } = createFixture('Bearer valid');
      verifyAsync.mockResolvedValue({ sub: userId, v: 0 });
      findUnique.mockResolvedValue({ id: userId, role, status: 'ACTIVE', tokenVersion: 0, emailVerifiedAt: null });
      await expect(guard.canActivate(context)).rejects.toMatchObject({
        status: 403, response: { code: 'EMAIL_VERIFICATION_REQUIRED' },
      });
    }
  });

  it('allows explicit verification and session management routes', async () => {
    for (const handler of [
      AuthController.prototype.getProfile, AuthController.prototype.logout,
      VerificationController.prototype.status, VerificationController.prototype.send,
      VerificationController.prototype.confirm, VerificationController.prototype.changeEmail,
    ]) {
      const { guard, context, verifyAsync, findUnique } = createFixture('Bearer valid', handler);
      verifyAsync.mockResolvedValue({ sub: userId, v: 0 });
      findUnique.mockResolvedValue({ id: userId, role: 'USER', status: 'ACTIVE', tokenVersion: 0, emailVerifiedAt: null });
      await expect(guard.canActivate(context)).resolves.toBe(true);
    }
  });

  it('does not bypass revocation on verification routes', async () => {
    const { guard, context, verifyAsync, findUnique } = createFixture('Bearer valid', VerificationController.prototype.send);
    verifyAsync.mockResolvedValue({ sub: userId, v: 0 });
    findUnique.mockResolvedValue({ id: userId, role: 'USER', status: 'ACTIVE', tokenVersion: 1, emailVerifiedAt: null });
    await expect(guard.canActivate(context)).rejects.toMatchObject({ status: 401 });
  });

  it('uses the current role from the database, not the JWT role', async () => {
    const { guard, context, request, verifyAsync, findUnique } =
      createFixture('Bearer valid');
    verifyAsync.mockResolvedValue({ sub: userId, role: 'OWNER', v: 0 });
    findUnique.mockResolvedValue({ id: userId, role: 'USER', status: 'ACTIVE', tokenVersion: 0, emailVerifiedAt: new Date() });

    await expect(guard.canActivate(context)).resolves.toBe(true);
    expect(findUnique).toHaveBeenCalledWith({
      where: { id: userId },
      select: { id: true, role: true, status: true, tokenVersion: true, emailVerifiedAt: true },
    });
    expect(request.user).toEqual({ sub: userId, role: 'USER' });
  });
});
