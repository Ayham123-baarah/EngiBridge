import type { MailMessage, MailTransport } from './mail.service.js';

export interface SmtpClient {
  sendMail(message: MailMessage & { from: { name: string; address: string } }): Promise<{ accepted: unknown[]; rejected: unknown[] }>;
}

export function gmailOptions(env: NodeJS.ProcessEnv = process.env) {
  const user = env.SMTP_USER?.trim();
  const pass = env.SMTP_APP_PASSWORD?.replace(/\s/g, '');
  if (!user || !/^[^\s@]+@gmail\.com$/i.test(user) || !pass || !/^[a-zA-Z0-9]{16}$/.test(pass)) {
    throw new Error('Configure SMTP_USER and SMTP_APP_PASSWORD before enabling email delivery');
  }

  return {
    host: 'smtp.gmail.com',
    port: 465,
    secure: true,
    auth: { user, pass },
    connectionTimeout: 10_000,
    greetingTimeout: 10_000,
    socketTimeout: 20_000,
    logger: false,
    debug: false,
    tls: { minVersion: 'TLSv1.2' as const, rejectUnauthorized: true },
  };
}

// A small adapter keeps Nodemailer-specific details out of the mail service.
export class GmailTransport implements MailTransport {
  constructor(private readonly client: SmtpClient, private readonly sender: string) {}

  async send(message: MailMessage): Promise<void> {
    const result = await this.client.sendMail({
      ...message,
      from: { name: 'EngiBridge', address: this.sender },
    });
    if (result.accepted.length !== 1 || result.rejected.length !== 0) {
      throw new Error('SMTP recipient was not accepted');
    }
  }
}
