import { createHmac, randomInt, timingSafeEqual } from 'node:crypto';

// Six digits, including codes that begin with zero.
export function generateOtp(): string {
  return randomInt(0, 1_000_000).toString().padStart(6, '0');
}

export function getOtpSecret(value = process.env.OTP_HMAC_SECRET): Buffer {
  if (!value || !/^[0-9a-fA-F]{64}$/.test(value)) {
    throw new Error('OTP_HMAC_SECRET must contain 64 hexadecimal characters');
  }
  return Buffer.from(value, 'hex');
}

export type OtpContext = {
  verificationId: string;
  userId: string;
  purpose: 'EMAIL_VERIFICATION' | 'PASSWORD_RESET';
};

export function hashOtp(code: string, context: OtpContext, secret: Buffer): string {
  // Bind a code to one specific challenge, account and purpose.
  return createHmac('sha256', secret)
    .update(JSON.stringify([context.verificationId, context.userId, context.purpose, code]))
    .digest('hex');
}

export function matchesOtp(
  code: string,
  expectedHash: string,
  context: OtpContext,
  secret: Buffer,
): boolean {
  if (!/^\d{6}$/.test(code) || !/^[0-9a-f]{64}$/.test(expectedHash)) return false;
  return timingSafeEqual(
    Buffer.from(hashOtp(code, context, secret), 'hex'),
    Buffer.from(expectedHash, 'hex'),
  );
}
