import { describe, expect, it } from 'vitest';
import { getJwtSecret } from './jwt-secret.js';

describe('getJwtSecret', () => {
  const valid = '9f'.repeat(32);

  it('returns a valid 32-byte hex key unchanged', () => {
    expect(getJwtSecret(valid)).toBe(valid);
  });

  it.each([undefined, '', 'test-secret', 'ab'.repeat(31), 'xz'.repeat(32)])(
    'rejects a missing or malformed secret (%s)',
    (secret) => {
      expect(() => getJwtSecret(secret)).toThrow('JWT_SECRET must be');
    },
  );
});
