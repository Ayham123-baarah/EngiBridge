import { Module } from '@nestjs/common';
import nodemailer from 'nodemailer';
import { GmailTransport, gmailOptions } from './gmail.transport.js';
import { MailService, type MailTransport } from './mail.service.js';
import { mailpitOptions, selectMailProvider } from './mailpit.config.js';

// Credentials are checked on demand so the existing application can start
// while email setup is incomplete. No fake successful delivery is permitted.
export function createGmailMailTransport(): MailTransport {
  return {
    assertReady: () => { gmailOptions(); },
    async send(message) {
      const options = gmailOptions();
      const client = nodemailer.createTransport(options);
      await new GmailTransport(client, options.auth.user).send(message);
    },
  };
}

export function createConfiguredMailTransport(): MailTransport {
  const gmail = createGmailMailTransport();
  return {
    assertReady() {
      if (selectMailProvider() === 'mailpit') {
        mailpitOptions();
      } else {
        gmail.assertReady?.();
      }
    },
    async send(message) {
      if (selectMailProvider() === 'gmail') {
        await gmail.send(message);
        return;
      }
      const client = nodemailer.createTransport(mailpitOptions());
      const result = await client.sendMail({
        ...message,
        from: { name: 'EngiBridge (local test)', address: 'no-reply@engibridge.test' },
      });
      if (result.accepted.length !== 1 || result.rejected.length !== 0) {
        throw new Error('Local SMTP recipient was not accepted');
      }
    },
  };
}

@Module({
  providers: [
    {
      provide: MailService,
      useFactory: () => new MailService(createConfiguredMailTransport()),
    },
  ],
  exports: [MailService],
})
export class MailModule {}
