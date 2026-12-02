import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { plainToInstance } from 'class-transformer';
import { validateSync } from 'class-validator';
import type { Request } from 'express';
import { PasswordResetRateLimit } from './password-reset-rate-limit.js';
import { PasswordResetController } from './password-reset.controller.js';
import { PasswordResetService } from './password-reset.service.js';
import { CompletePasswordResetDto, RequestPasswordResetDto } from './password-reset.dto.js';

const verificationId = 'ad27e7df-33b4-4dc6-8a95-e5c7628167c3';
const req = { ip: '127.0.0.1', socket: {} } as Request;

describe('Password reset endpoint contracts', () => {
  beforeEach(() => vi.stubEnv('OTP_HMAC_SECRET', 'ab'.repeat(32)));
  afterEach(() => vi.unstubAllEnvs());

  function fixture() {
    const request = vi.fn().mockResolvedValue({
      verificationId, message: 'If your account is eligible, a password reset code will be sent.',
    });
    const complete = vi.fn().mockResolvedValue(true);
    const limit = new PasswordResetRateLimit();
    return { request, complete, controller: new PasswordResetController(
      { request, complete } as unknown as PasswordResetService, limit) };
  }

  it('accepts a valid recovery email and rejects extra fields', () => {
    expect(validateSync(plainToInstance(RequestPasswordResetDto, { email: 'student@example.com' }))).toHaveLength(0);
    expect(validateSync(plainToInstance(RequestPasswordResetDto, { email: 'bad' })).length).toBeGreaterThan(0);
    expect(validateSync(plainToInstance(RequestPasswordResetDto, { email: 'student@example.com', userId: 'other' }),
      { whitelist: true, forbidNonWhitelisted: true }).length).toBeGreaterThan(0);
  });

  it('accepts six digits including leading zeros and validates the password', () => {
    const good = { verificationId, code: '012345', newPassword: 'Changed123' };
    expect(validateSync(plainToInstance(CompletePasswordResetDto, good))).toHaveLength(0);
    for (const bad of [
      { ...good, verificationId: 'invalid' },
      { ...good, code: 123456 },
      { ...good, code: '12345' },
      { ...good, newPassword: 'short' },
      { ...good, newPassword: 'a'.repeat(129) + '1' },
      { ...good, email: 'other@example.com' },
    ]) {
      expect(validateSync(plainToInstance(CompletePasswordResetDto, bad),
        { whitelist: true, forbidNonWhitelisted: true }).length).toBeGreaterThan(0);
    }
  });

  it('returns only the recovery identifier and generic message', async () => {
    const { controller, request } = fixture();
    const result = await controller.request(req, { email: 'student@example.com' });
    expect(request).toHaveBeenCalledWith('student@example.com');
    expect(Object.keys(result).sort()).toEqual(['message', 'verificationId']);
  });

  it('reports invalid codes without revealing the account state', async () => {
    const { controller, complete } = fixture();
    complete.mockResolvedValue(false);
    await expect(controller.complete(req, { verificationId, code: '012345', newPassword: 'Changed123' }))
      .rejects.toMatchObject({ status: 400, response: { code: 'RESET_INVALID' } });
  });

  it('requires OTP configuration before processing a reset', async () => {
    const { controller, request } = fixture();
    vi.stubEnv('OTP_HMAC_SECRET', '');
    await expect(controller.request(req, { email: 'student@example.com' })).rejects.toMatchObject({ status: 503 });
    expect(request).not.toHaveBeenCalled();
  });
});

describe('Password reset IP limiter', () => {
  afterEach(() => vi.useRealTimers());

  it('limits requests independently by IP and operation', () => {
    const limit = new PasswordResetRateLimit();
    for (let i = 0; i < 10; i++) limit.check('127.0.0.1', 'request');
    expect(() => limit.check('127.0.0.1', 'request')).toThrow();
    expect(() => limit.check('127.0.0.2', 'request')).not.toThrow();
    for (let i = 0; i < 30; i++) limit.check('127.0.0.1', 'complete');
    expect(() => limit.check('127.0.0.1', 'complete')).toThrow();
  });

  it('reopens the window after 15 minutes', () => {
    vi.useFakeTimers();
    const limit = new PasswordResetRateLimit();
    for (let i = 0; i < 10; i++) limit.check('127.0.0.1', 'request');
    expect(() => limit.check('127.0.0.1', 'request')).toThrow();
    vi.advanceTimersByTime(15 * 60_000);
    expect(() => limit.check('127.0.0.1', 'request')).not.toThrow();
  });
});
