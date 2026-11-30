import { Injectable } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { PrismaService } from '../../prisma/prisma.service.js';
import { generateOtp, getOtpSecret, hashOtp, matchesOtp } from './otp.utils.js';

const PURPOSE = 'EMAIL_VERIFICATION' as const;
const VALIDITY_MS = 10 * 60 * 1000;
const RESEND_MS = 60 * 1000;
const HOURLY_LIMIT = 5;
const MAX_ATTEMPTS = 5;

@Injectable()
export class VerificationService {
  constructor(private readonly prisma: PrismaService) {}

  async getEmailStatus(userId: string) {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { emailVerifiedAt: true },
    });
    return { verified: Boolean(user?.emailVerifiedAt) };
  }

  // Internal only: the raw code is for the mail service, never an HTTP response.
  async issueEmail(userId: string) {
    return this.prisma.$transaction(async (tx) => {
      // Serialize verification changes for the same account, including resends.
      await tx.$queryRaw`SELECT "id" FROM "User" WHERE "id" = ${userId}::uuid FOR UPDATE`;
      const user = await tx.user.findUnique({
        where: { id: userId },
        select: { email: true, emailVerifiedAt: true, status: true },
      });
      if (!user || user.status !== 'ACTIVE' || user.emailVerifiedAt) {
        return { status: 'unavailable' } as const;
      }

      const now = new Date();
      const where = { userId, purpose: PURPOSE };
      const latest = await tx.authVerification.findFirst({
        where, orderBy: { createdAt: 'desc' },
      });
      if (latest && now.getTime() - latest.createdAt.getTime() < RESEND_MS) {
        return { status: 'rate_limited' } as const;
      }
      const recentCount = await tx.authVerification.count({
        where: { ...where, createdAt: { gte: new Date(now.getTime() - 60 * 60 * 1000) } },
      });
      if (recentCount >= HOURLY_LIMIT) {
        return { status: 'rate_limited' } as const;
      }

      const verificationId = randomUUID();
      const code = generateOtp();
      const codeHash = hashOtp(code, { verificationId, userId, purpose: PURPOSE }, getOtpSecret());
      const expiresAt = new Date(now.getTime() + VALIDITY_MS);

      await tx.authVerification.updateMany({
        where: { ...where, usedAt: null, revokedAt: null },
        data: { revokedAt: now },
      });
      await tx.authVerification.create({
        data: { id: verificationId, ...where, codeHash, expiresAt, createdAt: now },
      });
      return { status: 'issued', verificationId, email: user.email, code, expiresAt } as const;
    }, { isolationLevel: 'ReadCommitted' });
  }

  // Keep failed deliveries in the issuance quota, but invalidate their codes.
  async revokeUndeliveredEmail(userId: string, verificationId: string): Promise<void> {
    await this.prisma.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT "id" FROM "User" WHERE "id" = ${userId}::uuid FOR UPDATE`;
      await tx.authVerification.updateMany({
        where: { id: verificationId, userId, purpose: PURPOSE, usedAt: null, revokedAt: null },
        data: { revokedAt: new Date() },
      });
    }, { isolationLevel: 'ReadCommitted' });
  }

  async verifyEmail(userId: string, verificationId: string, code: string) {
    return this.prisma.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT "id" FROM "User" WHERE "id" = ${userId}::uuid FOR UPDATE`;
      const user = await tx.user.findUnique({
        where: { id: userId },
        select: { emailVerifiedAt: true, status: true },
      });
      if (!user || user.status !== 'ACTIVE' || user.emailVerifiedAt) {
        return { status: 'unavailable' } as const;
      }

      const now = new Date();
      const challenge = await tx.authVerification.findFirst({
        where: { id: verificationId, userId, purpose: PURPOSE },
      });
      if (!challenge || challenge.usedAt || challenge.revokedAt) {
        return { status: 'invalid' } as const;
      }
      if (challenge.expiresAt <= now) return { status: 'expired' } as const;
      if (challenge.attempts >= MAX_ATTEMPTS) return { status: 'locked' } as const;

      if (!matchesOtp(code, challenge.codeHash, { verificationId, userId, purpose: PURPOSE }, getOtpSecret())) {
        const attempts = challenge.attempts + 1;
        await tx.authVerification.update({
          where: { id: verificationId },
          data: { attempts: { increment: 1 } },
        });
        // Return normally so the failed attempt is committed, not rolled back.
        return { status: attempts >= MAX_ATTEMPTS ? 'locked' : 'invalid' } as const;
      }

      await tx.authVerification.update({
        where: { id: verificationId }, data: { usedAt: now },
      });
      await tx.user.update({
        where: { id: userId },
        data: { emailVerifiedAt: now, tokenVersion: { increment: 1 } },
      });
      return { status: 'verified' } as const;
    }, { isolationLevel: 'ReadCommitted' });
  }
}
