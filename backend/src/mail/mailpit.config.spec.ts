import { describe, expect, it } from 'vitest';
import { mailpitOptions, selectMailProvider } from './mailpit.config.js';

describe('local mail configuration', () => {
  it('defaults to Gmail', () => {
    expect(selectMailProvider({})).toBe('gmail');
  });

  it('allows Mailpit only in explicit development mode', () => {
    expect(selectMailProvider({ NODE_ENV: 'development', MAIL_PROVIDER: 'mailpit' })).toBe('mailpit');
    for (const NODE_ENV of [undefined, 'production', 'test']) {
      expect(() => selectMailProvider({ NODE_ENV, MAIL_PROVIDER: 'mailpit' })).toThrow();
    }
  });

  it('rejects unknown providers', () => {
    expect(() => selectMailProvider({ MAIL_PROVIDER: 'unknown' })).toThrow();
  });

  it('restricts local delivery to loopback SMTP without credentials', () => {
    expect(mailpitOptions({ NODE_ENV: 'development', MAIL_PROVIDER: 'mailpit' })).toMatchObject({
      host: '127.0.0.1', port: 1025, secure: false, logger: false, debug: false,
    });
    expect(mailpitOptions({ NODE_ENV: 'development', MAIL_PROVIDER: 'mailpit' })).not.toHaveProperty('auth');
    expect(() => mailpitOptions({})).toThrow();
  });
});
