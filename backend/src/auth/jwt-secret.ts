/**
 * Fail closed if the JWT signing key is absent or does not match
 * the 32-byte random hexadecimal secret generated during setup.
 */
export function getJwtSecret(value: string | undefined): string {
  if (!value || !/^[0-9a-f]{64}$/i.test(value)) {
    throw new Error(
      'JWT_SECRET must be a 64-character hexadecimal secret (32 random bytes)',
    );
  }
  return value;
}
