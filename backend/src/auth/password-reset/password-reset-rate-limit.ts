import { Injectable, HttpException, HttpStatus } from '@nestjs/common';

// Bounded, process-local abuse protection. Use a shared limiter in a
// multi-instance deployment; never trust unconfigured forwarded IP headers.
@Injectable()
export class PasswordResetRateLimit {
  private readonly entries = new Map<string, { count: number; expiresAt: number }>();

  check(ip: string, action: 'request' | 'complete'): void {
    const now = Date.now();
    const key = action + ':' + ip;
    let entry = this.entries.get(key);
    if (!entry || entry.expiresAt <= now) {
      if (this.entries.size >= 10_000) {
        for (const [k, value] of this.entries) {
          if (value.expiresAt <= now) this.entries.delete(k);
        }
        if (!this.entries.has(key) && this.entries.size >= 10_000) this.reject();
      }
      entry = { count: 0, expiresAt: now + 15 * 60_000 };
      this.entries.set(key, entry);
    }
    if (entry.count >= (action === 'request' ? 10 : 30)) this.reject();
    entry.count++;
  }

  private reject(): never {
    throw new HttpException({
      code: 'RESET_RATE_LIMITED', message: 'Too many requests. Please try again later',
    }, HttpStatus.TOO_MANY_REQUESTS);
  }
}
