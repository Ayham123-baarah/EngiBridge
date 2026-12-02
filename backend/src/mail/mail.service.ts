import { brandLogo } from './brand-logo.js';

export interface MailMessage {
  to: string;
  subject: string;
  text: string;
  html: string;
  attachments?: { filename: string; cid: string; contentType: string; content: Buffer }[];
}

export interface MailTransport {
  assertReady?(): void;
  send(message: MailMessage): Promise<void>;
}

export class MailDeliveryError extends Error {
  constructor() {
    super('Email delivery is temporarily unavailable');
    this.name = 'MailDeliveryError';
  }
}

export class MailService {
  constructor(private readonly transport: MailTransport) {}

  assertReady(): void {
    try {
      this.transport.assertReady?.();
    } catch {
      throw new MailDeliveryError();
    }
  }

  async sendVerificationEmail(email: string, code: string): Promise<void> {
    return this.sendOtpEmail(email, code, false);
  }

  async sendPasswordResetEmail(email: string, code: string): Promise<void> {
    return this.sendOtpEmail(email, code, true);
  }

  private async sendOtpEmail(email: string, code: string, reset: boolean): Promise<void> {
    // Never allow arbitrary headers or HTML through the OTP template.
    if (!/^[^\s@,;<>]+@[^\s@,;<>]+\.[^\s@,;<>]+$/.test(email) || !/^\d{6}$/.test(code)) {
      throw new Error('Invalid verification email parameters');
    }

    const heading = reset ? 'Reset your password' : 'Verify your email';
    const instruction = reset
      ? 'Enter this one-time code in EngiBridge to reset your password.'
      : 'Enter this one-time code in EngiBridge to verify your email address.';
    const message: MailMessage = {
      to: email,
      subject: reset ? 'Reset your EngiBridge password' : 'Verify your EngiBridge email',
      attachments: [brandLogo],
      text: [
        reset ? 'Reset your EngiBridge password' : 'Welcome to EngiBridge!',
        (reset ? 'Your password reset code is: ' : 'Your email verification code is: ') + code,
        'This code expires in 10 minutes. Do not share it with anyone.',
        'If you did not request this code, you can ignore this message.',
      ].join('\n\n'),
      html: `<!doctype html>
<html lang="en"><body style="margin:0;background:#ebdab5;font-family:Arial,sans-serif;color:#332219">
<table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="background:#ebdab5"><tr><td align="center" style="padding:24px 12px">
<table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:480px;background:#fffaf1;border:1px solid #bda585;border-radius:16px;overflow:hidden">
<tr><td align="center" style="background:#5a2414;padding:24px 20px;border-radius:15px 15px 0 0;border-bottom:4px solid #26a8a1">
<img src="cid:engibridge-brand-logo" width="48" height="48" alt="" style="display:block;margin:0 auto 12px;border:0"><p style="margin:0;color:#f5e8cf;font-family:Georgia,serif;font-size:30px;font-weight:bold">EngiBridge</p>
<p style="margin:8px 0 0;color:#ebdab5;font-size:11px;letter-spacing:2px">BUILD &middot; CONNECT &middot; INNOVATE</p>
</td></tr>
<tr><td align="center" style="padding:28px 24px 24px">
<p style="margin:0 0 12px;color:#146b67;font-size:11px;letter-spacing:2px;font-weight:bold">ACCOUNT SECURITY</p>
<h1 style="margin:0 0 12px;font-size:24px;line-height:1.3;color:#5a2414">${heading}</h1>
<p style="margin:0 0 22px;font-size:15px;line-height:1.6;color:#6c5141">${instruction}</p>
<table role="presentation" width="100%" cellspacing="0" cellpadding="0"><tr><td align="center" style="background:#f5e8cf;border:1px solid #bda585;border-radius:12px;padding:20px 8px">
<p style="margin:0;color:#146b67;font-family:Arial,sans-serif;font-size:32px;font-weight:bold;letter-spacing:5px">${code}</p>
</td></tr></table>
<p style="margin:14px 0 0;font-size:13px;color:#6c5141">Valid for <strong>10 minutes</strong></p>
<p style="margin:22px 0 0;padding:12px;background:#e7f3ef;border-radius:8px;font-size:13px;line-height:1.5;color:#146b67">For your security, never share this code with anyone.</p>
</td></tr>
<tr><td align="center" style="padding:18px 24px;border-top:1px solid #bda585;font-size:12px;line-height:1.6;color:#6c5141">If you did not request this code, you can ignore this message.<br><strong style="color:#5a2414">The EngiBridge team</strong></td></tr>
</table></td></tr></table></body></html>`,
    };

    try {
      await this.transport.send(message);
    } catch {
      // SMTP errors can contain sensitive message or authentication details.
      throw new MailDeliveryError();
    }
  }
}
