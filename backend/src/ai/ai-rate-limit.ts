import { AiError } from './ai-errors.js';

const minute = 60_000;
const day = 24 * 60 * minute;

// Process-local, reset on restart. The validated daily cap bounds the history
// even when every request comes from a different account.
export class AiRateLimit {
  private attempts: { userId: string; at: number }[] = [];
  private readonly active = new Set<string>();

  constructor(private readonly dailyLimit: number) {}

  async run(userId: string, task: () => Promise<string>): Promise<string> {
    if (this.active.has(userId) || this.active.size >= 3) {
      throw new AiError('AI_RATE_LIMITED');
    }
    const now = Date.now();
    this.attempts = this.attempts.filter(({ at }) => at > now - day);
    const user = this.attempts.filter((entry) => entry.userId === userId);
    if (this.attempts.length >= this.dailyLimit || user.length >= 30) {
      throw new AiError('AI_DAILY_LIMIT_REACHED');
    }
    if (user.filter(({ at }) => at > now - minute).length >= 5) {
      throw new AiError('AI_RATE_LIMITED');
    }

    // Reserve synchronously. Failed provider calls may still consume quota.
    this.attempts.push({ userId, at: now });
    this.active.add(userId);
    try {
      return await task();
    } finally {
      this.active.delete(userId);
    }
  }
}
