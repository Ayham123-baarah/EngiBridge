import { Injectable } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import * as argon2 from 'argon2';
import { PrismaService } from '../../prisma/prisma.service.js';
import { MailService } from '../../mail/mail.service.js';
import { generateOtp, getOtpSecret, hashOtp, matchesOtp } from '../verification/otp.utils.js';

const PURPOSE = 'PASSWORD_RESET' as const;
const VALIDITY_MS = 10 * 60_000;
const RESEND_MS = 60_000;
const HOURLY_LIMIT = 5;
const MAX_ATTEMPTS = 5;
const RESPONSE = 'If your account is eligible, a password reset code will be sent.';

@Injectable()
export class PasswordResetService {
  constructor(private readonly prisma: PrismaService, private readonly mail: MailService) {}

  async request(email: string) {
    const normalized = email.trim().toLowerCase();
    const verificationId = randomUUID();
    // Always return the same response shape, including a random ID for
    // unknown, ineligible, throttled or undeliverable accounts.
    const response = { verificationId, message: RESPONSE };
    const secret = getOtpSecret();
    this.mail.assertReady();
    const candidate = await this.prisma.user.findUnique({
      where: { email: normalized }, select: { id: true },
    });
    if (!candidate) return response;

    const challenge = await this.prisma.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT "id" FROM "User" WHERE "id" = ${candidate.id}::uuid FOR UPDATE`;
      const user = await tx.user.findUnique({
        where: { id: candidate.id },
        select: { email: true, emailVerifiedAt: true, status: true },
      });
      if (!user || user.email !== normalized || user.status !== 'ACTIVE' || !user.emailVerifiedAt) return null;

      const now = new Date();
      const where = { userId: candidate.id, purpose: PURPOSE };
      const latest = await tx.authVerification.findFirst({ where, orderBy: { createdAt: 'desc' } });
      if (latest && now.getTime() - latest.createdAt.getTime() < RESEND_MS) return null;
      if (await tx.authVerification.count({
        where: { ...where, createdAt: { gte: new Date(now.getTime() - 60 * 60_000) } },
      }) >= HOURLY_LIMIT) return null;

      const code = generateOtp();
      await tx.authVerification.updateMany({
        where: { ...where, usedAt: null, revokedAt: null }, data: { revokedAt: now },
      });
      await tx.authVerification.create({
        data: { ...where, id: verificationId,
          codeHash: hashOtp(code, { verificationId, userId: candidate.id, purpose: PURPOSE }, secret),
          expiresAt: new Date(now.getTime() + VALIDITY_MS), createdAt: now },
      });
      return { code, email: user.email };
    }, { isolationLevel: 'ReadCommitted' });

    if (challenge) {
      try {
        await this.mail.sendPasswordResetEmail(challenge.email, challenge.code);
      } catch {
        // Keep failed attempts in the quota and never disclose delivery status.
        await this.prisma.authVerification.updateMany({
          where: { id: verificationId, userId: candidate.id, purpose: PURPOSE, usedAt: null, revokedAt: null },
          data: { revokedAt: new Date() },
        });
      }
    }
    return response;
  }

  async complete(verificationId: string, code: string, newPassword: string) {
    const secret = getOtpSecret();
    const candidate = await this.prisma.authVerification.findUnique({
      where: { id: verificationId }, select: { userId: true, purpose: true },
    });
    if (!candidate || candidate.purpose !== PURPOSE) return false;
    const userId = candidate.userId;

    return this.prisma.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT "id" FROM "User" WHERE "id" = ${userId}::uuid FOR UPDATE`;
      const user = await tx.user.findUnique({
        where: { id: userId }, select: { status: true, emailVerifiedAt: true },
      });
      if (!user || user.status !== 'ACTIVE' || !user.emailVerifiedAt) return false;

      const challenge = await tx.authVerification.findFirst({
        where: { id: verificationId, userId, purpose: PURPOSE },
      });
      if (!challenge || challenge.revokedAt || challenge.usedAt ||
          challenge.expiresAt <= new Date() || challenge.attempts >= MAX_ATTEMPTS) return false;

      if (!matchesOtp(code, challenge.codeHash, { verificationId, userId, purpose: PURPOSE }, secret)) {
        await tx.authVerification.update({
          where: { id: verificationId }, data: { attempts: { increment: 1 } },
        });
        return false;
      }

      const passwordHash = await argon2.hash(newPassword, { type: argon2.argon2id });
      const now = new Date();
      if (challenge.expiresAt <= now) return false;
      await tx.authVerification.update({ where: { id: verificationId }, data: { usedAt: now } });
      await tx.authVerification.updateMany({
        where: { userId, purpose: PURPOSE, usedAt: null, revokedAt: null }, data: { revokedAt: now },
      });
      await tx.user.update({
        where: { id: userId }, data: { passwordHash, tokenVersion: { increment: 1 } },
      });
      return true;
    }, { isolationLevel: 'ReadCommitted' });
  }
}
