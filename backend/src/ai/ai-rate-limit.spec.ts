import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { AiRateLimit } from './ai-rate-limit.js';

describe('AiRateLimit', () => {
  const ok = () => Promise.resolve('ok');
  let limits: AiRateLimit;

  beforeEach(() => {
    vi.useFakeTimers();
    vi.setSystemTime(0);
    limits = new AiRateLimit(100);
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  it('counts five attempts in a rolling minute per user, including failures', async () => {
    await expect(
      limits.run('a', () => Promise.reject(new Error('failure'))),
    ).rejects.toThrow('failure');
    for (let i = 1; i < 5; i++) await limits.run('a', ok);
    vi.setSystemTime(59_999);
    const blocked = vi.fn(ok);
    await expect(limits.run('a', blocked)).rejects.toMatchObject({
      status: 429,
      response: { code: 'AI_RATE_LIMITED' },
    });
    expect(blocked).not.toHaveBeenCalled();
    await limits.run('b', ok);
    vi.setSystemTime(60_000);
    await expect(limits.run('a', ok)).resolves.toBe('ok');
  });

  it('expires daily attempts individually after 24 hours', async () => {
    for (let i = 0; i < 30; i++) {
      vi.setSystemTime(i * 60_000);
      await limits.run('a', ok);
    }
    vi.setSystemTime(86_399_999);
    await expect(limits.run('a', ok)).rejects.toMatchObject({
      response: { code: 'AI_DAILY_LIMIT_REACHED' },
    });
    await limits.run('b', ok);
    vi.setSystemTime(86_400_000);
    await limits.run('a', ok);
    await expect(limits.run('a', ok)).rejects.toMatchObject({ status: 429 });
  });

  it('bounds total attempts across users and releases capacity on expiry', async () => {
    limits = new AiRateLimit(2);
    await limits.run('a', ok);
    await expect(
      limits.run('b', () => {
        throw new Error('failure');
      }),
    ).rejects.toThrow('failure');
    await expect(limits.run('c', ok)).rejects.toMatchObject({
      status: 429,
      response: { code: 'AI_DAILY_LIMIT_REACHED' },
    });
    vi.setSystemTime(86_400_000);
    await expect(limits.run('c', ok)).resolves.toBe('ok');
  });

  it('holds one slot per user and three globally, releasing on rejection and success', async () => {
    let fail!: (error: Error) => void;
    let finish!: (result: string) => void;
    const first = new Promise<string>((_, reject) => {
      fail = reject;
    });
    const other = new Promise<string>((resolve) => {
      finish = resolve;
    });
    const a = limits.run('a', () => first);
    await expect(limits.run('a', ok)).rejects.toMatchObject({ status: 429 });
    const b = limits.run('b', () => other);
    const c = limits.run('c', () => other);
    await expect(limits.run('d', ok)).rejects.toMatchObject({ status: 429 });
    fail(new Error('failed'));
    await expect(a).rejects.toThrow('failed');
    await limits.run('a', ok);
    await limits.run('d', ok);
    finish('ok');
    await Promise.all([b, c]);
    await limits.run('b', ok);
  });
});
