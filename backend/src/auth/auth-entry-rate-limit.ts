import { Injectable, HttpException, HttpStatus } from '@nestjs/common';

type Action = 'login' | 'register' | 'username';
const limits: Record<Action, number> = { login: 30, register: 8, username: 90 };

// Bounded process-local throttling; use a shared limiter for multi-instance deployments.
// Use Express's configured IP, never untrusted forwarded headers.
@Injectable()
export class AuthEntryRateLimit {
  private readonly entries = new Map<string, {count:number; expiresAt:number}>();
  check(ip: string, action: Action) {
    const now = Date.now();
    const key = action + ':' + ip;
    let entry = this.entries.get(key);
    if (!entry || entry.expiresAt <= now) {
      if (this.entries.size >= 10000) {
        for (const [k,v] of this.entries) if (v.expiresAt <= now) this.entries.delete(k);
        if (!this.entries.has(key) && this.entries.size >= 10000) this.reject();
      }
      entry = {count:0,expiresAt:now+15*60_000};
      this.entries.set(key,entry);
    }
    if (entry.count >= limits[action]) this.reject();
    entry.count++;
  }
  private reject(): never {
    throw new HttpException({code:'AUTH_RATE_LIMITED',message:'Too many requests. Please try again later'},HttpStatus.TOO_MANY_REQUESTS);
  }
}
