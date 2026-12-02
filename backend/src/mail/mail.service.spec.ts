import { describe, expect, it, vi } from 'vitest';
import { MailDeliveryError, MailService } from './mail.service.js';
import { GmailTransport, gmailOptions } from './gmail.transport.js';

describe('MailService', () => {
  it('creates a verification email with plain text and HTML', async () => {
    const send = vi.fn().mockResolvedValue(undefined);
    await new MailService({ send }).sendVerificationEmail('student@example.com', '012345');
    expect(send).toHaveBeenCalledWith({
      to: 'student@example.com',
      subject: 'Verify your EngiBridge email',
      text: expect.stringContaining('012345'),
      html: expect.stringContaining('012345'),
      attachments: [expect.objectContaining({ cid: 'engibridge-brand-logo', contentType: 'image/png', content: expect.any(Buffer) })],
    });
  });

  it('uses a distinct password reset email template', async () => {
    const send = vi.fn().mockResolvedValue(undefined);
    await new MailService({ send }).sendPasswordResetEmail('student@example.com', '012345');
    expect(send).toHaveBeenCalledWith(expect.objectContaining({
      subject: 'Reset your EngiBridge password',
      text: expect.stringContaining('Your password reset code is: 012345'),
      html: expect.stringContaining('Reset your password'),
    }));
  });

  it('rejects unsafe recipients and invalid codes', async () => {
    const send = vi.fn();
    const service = new MailService({ send });
    await expect(service.sendVerificationEmail('student@example.com\r\nBcc: other@example.com', '012345')).rejects.toThrow();
    await expect(service.sendVerificationEmail('student@example.com', '<script>')).rejects.toThrow();
    expect(send).not.toHaveBeenCalled();
  });

  it('does not expose transport errors', async () => {
    const send = vi.fn().mockRejectedValue(new Error('private SMTP details'));
    await expect(new MailService({ send }).sendVerificationEmail('student@example.com', '012345')).rejects.toThrow(MailDeliveryError);
  });
});

describe('GmailTransport', () => {
  it('requires valid credentials and enables TLS', () => {
    expect(() => gmailOptions({})).toThrow();
    expect(() => gmailOptions({ SMTP_USER: 'test@gmail.com', SMTP_APP_PASSWORD: 'wrong' })).toThrow();
    expect(gmailOptions({
      SMTP_USER: 'test@gmail.com',
      SMTP_APP_PASSWORD: 'abcd efgh ijkl mnop',
    })).toMatchObject({
      host: 'smtp.gmail.com', port: 465, secure: true,
      auth: { user: 'test@gmail.com', pass: 'abcdefghijklmnop' },
      tls: { minVersion: 'TLSv1.2', rejectUnauthorized: true },
      logger: false, debug: false,
    });
  });

  it('uses the configured sender and accepts successful delivery', async () => {
    const sendMail = vi.fn().mockResolvedValue({ accepted: ['student@example.com'], rejected: [] });
    const service = new MailService(new GmailTransport({ sendMail }, 'test@gmail.com'));
    await service.sendVerificationEmail('student@example.com', '012345');
    expect(sendMail).toHaveBeenCalledWith(expect.objectContaining({
      from: { name: 'EngiBridge', address: 'test@gmail.com' },
      to: 'student@example.com',
    }));
  });

  it('rejects messages without an accepted recipient', async () => {
    const sendMail = vi.fn().mockResolvedValue({ accepted: [], rejected: ['student@example.com'] });
    const service = new MailService(new GmailTransport({ sendMail }, 'test@gmail.com'));
    await expect(service.sendVerificationEmail('student@example.com', '012345')).rejects.toThrow(MailDeliveryError);
  });
});
