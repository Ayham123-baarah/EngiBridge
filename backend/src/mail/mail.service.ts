export interface MailMessage {
  to: string;
  subject: string;
  text: string;
  html: string;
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
    // Never allow arbitrary headers or HTML through the OTP template.
    if (!/^[^\s@,;<>]+@[^\s@,;<>]+\.[^\s@,;<>]+$/.test(email) || !/^\d{6}$/.test(code)) {
      throw new Error('Invalid verification email parameters');
    }

    const message: MailMessage = {
      to: email,
      subject: 'Verify your EngiBridge email',
      text: [
        'Welcome to EngiBridge!',
        'Your email verification code is: ' + code,
        'This code expires in 10 minutes. Do not share it with anyone.',
        'If you did not request this code, you can ignore this message.',
      ].join('\n\n'),
      html: `<!doctype html>
<html lang="en"><body style="margin:0;background:#f4f5f7;font-family:Arial,sans-serif;color:#202932">
<table role="presentation" width="100%" cellspacing="0" cellpadding="24"><tr><td align="center">
<table role="presentation" width="100%" cellspacing="0" cellpadding="24" style="max-width:480px;background:#fff;border:1px solid #e1e5e9;border-radius:12px">
<tr><td>
<h1 style="color:#167d75;margin-top:0">EngiBridge</h1>
<h2>Verify your email address</h2>
<p>Enter this code to verify your EngiBridge account:</p>
<p style="font-size:32px;font-weight:bold;letter-spacing:6px;text-align:center;background:#eef7f6;padding:16px;color:#167d75">${code}</p>
<p>This code expires in 10 minutes. Do not share it with anyone.</p>
<p style="color:#58646d;font-size:14px">If you did not request this code, you can ignore this message.</p>
</td></tr></table></td></tr></table></body></html>`,
    };

    try {
      await this.transport.send(message);
    } catch {
      // SMTP errors can contain sensitive message or authentication details.
      throw new MailDeliveryError();
    }
  }
}
