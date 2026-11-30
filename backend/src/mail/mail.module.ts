import { Module } from '@nestjs/common';
import nodemailer from 'nodemailer';
import { GmailTransport, gmailOptions } from './gmail.transport.js';
import { MailService, type MailTransport } from './mail.service.js';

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

@Module({
  providers: [
    {
      provide: MailService,
      useFactory: () => new MailService(createGmailMailTransport()),
    },
  ],
  exports: [MailService],
})
export class MailModule {}
