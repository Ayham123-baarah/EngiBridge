import 'dotenv/config';

function positiveInt(value: string | undefined, fallback: number, max: number) {
  if (value === undefined) return fallback;
  return /^[1-9]\d*$/.test(value) && Number(value) <= max ? Number(value) : 0;
}

// Snapshot configuration at startup. Invalid AI settings only disable AI calls.
export class AiConfig {
  readonly model = process.env.AI_MODEL ?? 'gemini-helium';
  readonly timeoutMs = positiveInt(process.env.AI_TIMEOUT_MS, 45_000, 120_000);
  readonly maxOutputTokens = positiveInt(
    process.env.AI_MAX_OUTPUT_TOKENS,
    1024,
    8192,
  );
  readonly globalDailyLimit = positiveInt(
    process.env.AI_GLOBAL_DAILY_LIMIT,
    100,
    10_000,
  );
  readonly enabled = process.env.AI_ENABLED === 'true';
  readonly valid =
    (process.env.AI_PROVIDER ?? 'gemini') === 'gemini' &&
    /^[a-zA-Z0-9][a-zA-Z0-9._-]{0,127}$/.test(this.model) &&
    this.timeoutMs > 0 &&
    this.maxOutputTokens > 0 &&
    this.globalDailyLimit > 0;
}
