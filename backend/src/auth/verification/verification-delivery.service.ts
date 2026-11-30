import { Injectable } from '@nestjs/common';
import { MailService } from '../../mail/mail.service.js';
import { VerificationService } from './verification.service.js';

@Injectable()
export class VerificationDeliveryService {
  constructor(
    private readonly verification: VerificationService,
    private readonly mail: MailService,
  ) {}

  async sendEmailChallenge(userId: string) {
    // Fail before consuming quota if SMTP credentials are missing.
    this.mail.assertReady();
    const challenge = await this.verification.issueEmail(userId);
    if (challenge.status !== 'issued') return challenge;

    // SMTP is deliberately outside the database transaction.
    try {
      await this.mail.sendVerificationEmail(challenge.email, challenge.code);
    } catch (error) {
      await this.verification.revokeUndeliveredEmail(userId, challenge.verificationId);
      throw error;
    }

    // Never expose the raw OTP or protected hash to callers.
    return {
      status: 'sent',
      verificationId: challenge.verificationId,
      expiresAt: challenge.expiresAt,
    } as const;
  }
}
