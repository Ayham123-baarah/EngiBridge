import { describe, expect, it } from 'vitest';
import { generateOtp, getOtpSecret, hashOtp, matchesOtp } from './otp.utils.js';

const secret = Buffer.alloc(32, 42);
const context = {
  verificationId: 'challenge-one',
  userId: 'user-one',
  purpose: 'EMAIL_VERIFICATION',
} as const;

describe('OTP utilities', () => {
  it('generates exactly six decimal digits', () => {
    for (let i = 0; i < 100; i++) {
      expect(generateOtp()).toMatch(/^\d{6}$/);
    }
  });

  it('accepts a valid code, including leading zeroes', () => {
    const hash = hashOtp('012345', context, secret);
    expect(hash).toMatch(/^[0-9a-f]{64}$/);
    expect(matchesOtp('012345', hash, context, secret)).toBe(true);
    expect(matchesOtp('012346', hash, context, secret)).toBe(false);
    expect(matchesOtp('12345', hash, context, secret)).toBe(false);
    expect(matchesOtp('012345', 'invalid', context, secret)).toBe(false);
  });

  it('binds hashes to the challenge, user, purpose and secret', () => {
    const hash = hashOtp('012345', context, secret);
    expect(matchesOtp('012345', hash, { ...context, verificationId: 'other' }, secret)).toBe(false);
    expect(matchesOtp('012345', hash, { ...context, userId: 'other' }, secret)).toBe(false);
    expect(matchesOtp('012345', hash, { ...context, purpose: 'PASSWORD_RESET' }, secret)).toBe(false);
    expect(matchesOtp('012345', hash, context, Buffer.alloc(32, 43))).toBe(false);
  });

  it('rejects missing or malformed configuration', () => {
    expect(() => getOtpSecret('')).toThrow('OTP_HMAC_SECRET');
    expect(() => getOtpSecret('a'.repeat(63))).toThrow('OTP_HMAC_SECRET');
    expect(() => getOtpSecret('z'.repeat(64))).toThrow('OTP_HMAC_SECRET');
    expect(getOtpSecret('ab'.repeat(32))).toHaveLength(32);
  });
});
