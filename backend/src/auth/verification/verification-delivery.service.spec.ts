import { describe, expect, it, vi } from 'vitest';
import { MailDeliveryError, MailService } from '../../mail/mail.service.js';
import { VerificationService } from './verification.service.js';
import { VerificationDeliveryService } from './verification-delivery.service.js';

const userId = 'user-id';
const expiresAt = new Date('2026-11-30T12:10:00Z');
const issued = {
  status: 'issued', verificationId: 'challenge-id', email: 'student@example.com',
  code: '012345', expiresAt,
} as const;

function fixture() {
  const issueEmail = vi.fn().mockResolvedValue(issued);
  const revokeUndeliveredEmail = vi.fn().mockResolvedValue(undefined);
  const assertReady = vi.fn();
  const send = vi.fn().mockResolvedValue(undefined);
  const verification = { issueEmail, revokeUndeliveredEmail } as unknown as VerificationService;
  const mail = new MailService({ assertReady, send });
  return { service: new VerificationDeliveryService(verification, mail), issueEmail, revokeUndeliveredEmail, assertReady, send };
}

describe('VerificationDeliveryService', () => {
  it('sends a challenge without returning the raw code', async () => {
    const { service, issueEmail, send, revokeUndeliveredEmail } = fixture();
    expect(await service.sendEmailChallenge(userId)).toEqual({
      status: 'sent', verificationId: issued.verificationId, expiresAt,
    });
    expect(issueEmail).toHaveBeenCalledWith(userId);
    expect(send).toHaveBeenCalledWith(expect.objectContaining({ to: issued.email, text: expect.stringContaining(issued.code) }));
    expect(revokeUndeliveredEmail).not.toHaveBeenCalled();
  });

  it('does not consume quota when email configuration is missing', async () => {
    const { service, assertReady, issueEmail, send } = fixture();
    assertReady.mockImplementation(() => { throw new Error('missing configuration'); });
    await expect(service.sendEmailChallenge(userId)).rejects.toThrow(MailDeliveryError);
    expect(issueEmail).not.toHaveBeenCalled();
    expect(send).not.toHaveBeenCalled();
  });

  it('does not send for rate-limited or unavailable accounts', async () => {
    const { service, issueEmail, send } = fixture();
    for (const status of ['rate_limited', 'unavailable']) {
      issueEmail.mockResolvedValue({ status });
      expect(await service.sendEmailChallenge(userId)).toEqual({ status });
    }
    expect(send).not.toHaveBeenCalled();
  });

  it('revokes the specific challenge if delivery fails', async () => {
    const { service, send, revokeUndeliveredEmail } = fixture();
    send.mockRejectedValue(new Error('sensitive SMTP error'));
    await expect(service.sendEmailChallenge(userId)).rejects.toThrow(MailDeliveryError);
    expect(revokeUndeliveredEmail).toHaveBeenCalledWith(userId, issued.verificationId);
  });
});
