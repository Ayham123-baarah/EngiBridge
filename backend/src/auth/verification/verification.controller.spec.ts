import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { Request } from 'express';
import { plainToInstance } from 'class-transformer';
import { validateSync } from 'class-validator';
import { MailDeliveryError } from '../../mail/mail.service.js';
import { VerificationController } from './verification.controller.js';
import { VerificationService } from './verification.service.js';
import { VerificationDeliveryService } from './verification-delivery.service.js';
import { ChangeUnverifiedEmailDto } from './change-email.dto.js';
import { VerifyEmailDto } from './verify-email.dto.js';

const userId = 'e4d4ed58-50c4-496c-b0d5-b52312ae5b88';
const verificationId = 'ad27e7df-33b4-4dc6-8a95-e5c7628167c3';
const request = { user: { sub: userId } } as Request & { user: { sub: string } };

function fixture() {
  const getEmailStatus = vi.fn().mockResolvedValue({ verified: false });
  const changeUnverifiedEmail = vi.fn().mockResolvedValue({ changed: true, email: 'new@example.com' });
  const verifyEmail = vi.fn().mockResolvedValue({ status: 'verified' });
  const sendEmailChallenge = vi.fn().mockResolvedValue({
    status: 'sent', verificationId, expiresAt: new Date('2026-11-30T12:10:00Z'),
  });
  const controller = new VerificationController(
    { getEmailStatus, verifyEmail, changeUnverifiedEmail } as unknown as VerificationService,
    { sendEmailChallenge } as unknown as VerificationDeliveryService,
  );
  return { controller, getEmailStatus, verifyEmail, sendEmailChallenge, changeUnverifiedEmail };
}

describe('VerificationController', () => {
  beforeEach(() => vi.stubEnv('OTP_HMAC_SECRET', 'ab'.repeat(32)));
  afterEach(() => vi.unstubAllEnvs());

  it('reads verification status for the authenticated account', async () => {
    const { controller, getEmailStatus } = fixture();
    expect(await controller.status(request)).toEqual({ verified: false });
    expect(getEmailStatus).toHaveBeenCalledWith(userId);
  });

  it('returns only challenge metadata from the send endpoint', async () => {
    const { controller, sendEmailChallenge } = fixture();
    const result = await controller.send(request);
    expect(result).toEqual({ verificationId, expiresAt: new Date('2026-11-30T12:10:00Z') });
    expect(sendEmailChallenge).toHaveBeenCalledWith(userId);
  });

  it('maps account rate limiting to HTTP 429', async () => {
    const { controller, sendEmailChallenge } = fixture();
    sendEmailChallenge.mockResolvedValue({ status: 'rate_limited' });
    await expect(controller.send(request)).rejects.toMatchObject({ status: 429 });
  });

  it('maps unavailable accounts to HTTP 409', async () => {
    const { controller, sendEmailChallenge } = fixture();
    sendEmailChallenge.mockResolvedValue({ status: 'unavailable' });
    await expect(controller.send(request)).rejects.toMatchObject({ status: 409 });
  });

  it('reports a safe HTTP 503 when email delivery fails', async () => {
    const { controller, sendEmailChallenge } = fixture();
    sendEmailChallenge.mockRejectedValue(new MailDeliveryError());
    await expect(controller.send(request)).rejects.toMatchObject({ status: 503 });
  });

  it('rejects missing OTP configuration before issuing codes', async () => {
    const { controller, sendEmailChallenge } = fixture();
    vi.stubEnv('OTP_HMAC_SECRET', '');
    await expect(controller.send(request)).rejects.toMatchObject({ status: 503 });
    expect(sendEmailChallenge).not.toHaveBeenCalled();
  });

  it('confirms a challenge only for the authenticated user', async () => {
    const { controller, verifyEmail } = fixture();
    expect(await controller.confirm(request, { verificationId, code: '012345' })).toMatchObject({ verified: true });
    expect(verifyEmail).toHaveBeenCalledWith(userId, verificationId, '012345');
  });

  it('maps invalid, expired, locked and unavailable challenges to safe errors', async () => {
    const { controller, verifyEmail } = fixture();
    for (const [status, httpStatus] of [['invalid', 400], ['expired', 400], ['locked', 429], ['unavailable', 409]] as const) {
      verifyEmail.mockResolvedValue({ status });
      await expect(controller.confirm(request, { verificationId, code: '012345' })).rejects.toMatchObject({ status: httpStatus });
    }
  });

  it('corrects email for the authenticated account only', async () => {
    const { controller, changeUnverifiedEmail } = fixture();
    expect(await controller.changeEmail(request, { email: 'new@example.com', password: 'test-password' })).toEqual({ changed: true, email: 'new@example.com' });
    expect(changeUnverifiedEmail).toHaveBeenCalledWith(userId, 'new@example.com', 'test-password');
    expect(validateSync(plainToInstance(ChangeUnverifiedEmailDto, { email: 'bad', password: '' })).length).toBeGreaterThan(0);
    expect(validateSync(plainToInstance(ChangeUnverifiedEmailDto, { email: 'new@example.com', password: 'test-password', userId: 'other' }), { whitelist: true, forbidNonWhitelisted: true }).length).toBeGreaterThan(0);
  });

  it('validates UUID and six-character code without losing leading zeros', () => {
    const good = plainToInstance(VerifyEmailDto, { verificationId, code: '012345' });
    expect(validateSync(good)).toHaveLength(0);
    for (const value of [
      { verificationId: 'invalid', code: '012345' },
      { verificationId, code: 123456 },
      { verificationId, code: '12345' },
      { verificationId, code: 'abcdef' },
      { verificationId, code: '012345', userId: 'other' },
    ]) {
      expect(validateSync(plainToInstance(VerifyEmailDto, value), { whitelist: true, forbidNonWhitelisted: true }).length).toBeGreaterThan(0);
    }
  });
});
