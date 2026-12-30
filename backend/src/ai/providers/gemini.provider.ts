import { AiError } from '../ai-errors.js';
import type { AiConfig } from '../ai.config.js';
import type { AiProvider, StructuredResponse } from './ai-provider.js';

function record(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

// Bound the whole envelope, including hidden parts, before parsing JSON.
async function readEnvelope(response: Response): Promise<unknown> {
  if (!response.body) throw new AiError('AI_INVALID_RESPONSE');
  const reader = response.body.getReader();
  const decoder = new TextDecoder('utf-8', { fatal: true });
  let bytes = 0;
  let json = '';
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      bytes += value.byteLength;
      if (bytes > 512 * 1024) {
        throw new AiError('AI_INVALID_RESPONSE');
      }
      json += decoder.decode(value, { stream: true });
    }
    return JSON.parse(json + decoder.decode()) as unknown;
  } catch {
    // Also stop reading if a malformed UTF-8 chunk arrived before EOF.
    await reader.cancel().catch(() => undefined);
    throw new AiError('AI_INVALID_RESPONSE');
  } finally {
    reader.releaseLock();
  }
}

function extractText(data: unknown): string {
  const candidate: unknown =
    record(data) && Array.isArray(data.candidates)
      ? data.candidates[0]
      : undefined;
  // Only a normal stop is complete. Never return partial or blocked text.
  if (
    !record(candidate) ||
    candidate.finishReason !== 'STOP' ||
    !record(candidate.content) ||
    !Array.isArray(candidate.content.parts)
  ) {
    throw new AiError('AI_INVALID_RESPONSE');
  }
  let result = '';
  for (const part of candidate.content.parts as unknown[]) {
    if (!record(part)) throw new AiError('AI_INVALID_RESPONSE');
    if (part.thought === true) continue;
    if (
      (part.thought !== undefined && part.thought !== false) ||
      typeof part.text !== 'string'
    ) {
      throw new AiError('AI_INVALID_RESPONSE');
    }
    result += part.text;
  }
  if (!result.trim()) throw new AiError('AI_INVALID_RESPONSE');
  return result.trim();
}

const thinkingLevels = ['MINIMAL', 'LOW', 'MEDIUM', 'HIGH', 'XHIGH'] as const;

export class GeminiProvider implements AiProvider {
  readonly #key: string;

  static fromEnvironment(config: AiConfig): GeminiProvider | null {
    const key = process.env.GEMINI_API_KEY?.trim();
    if (!key || !/^[\x21-\x7e]+$/.test(key)) return null;
    const value = process.env.GEMINI_THINKING_LEVEL?.trim().toUpperCase();
    const level = thinkingLevels.find((item) => item === value);
    if (value && !level) return null;
    return new GeminiProvider(config, key, level);
  }

  constructor(
    private readonly config: AiConfig,
    key: string,
    private readonly thinkingLevel?: (typeof thinkingLevels)[number],
  ) {
    this.#key = key;
  }

  async generate(
    prompt: string,
    structured?: StructuredResponse,
  ): Promise<string> {
    const { model, timeoutMs, maxOutputTokens } = this.config;
    const signal = AbortSignal.timeout(timeoutMs);
    try {
      const response = await fetch(
        `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
        {
          method: 'POST',
          redirect: 'error',
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': this.#key,
          },
          body: JSON.stringify({
            contents: [{ parts: [{ text: prompt }] }],
            generationConfig: {
              maxOutputTokens,
              responseMimeType: structured ? 'application/json' : undefined,
              responseJsonSchema: structured?.jsonSchema,
              thinkingConfig: this.thinkingLevel
                ? { thinkingLevel: this.thinkingLevel }
                : undefined,
            },
          }),
          signal,
        },
      );
      if (!response.ok) {
        await response.body?.cancel();
        throw new AiError(
          response.status === 429 ? 'AI_PROVIDER_LIMITED' : 'AI_UNAVAILABLE',
        );
      }
      const text = extractText(await readEnvelope(response));
      if (text.includes(this.#key)) throw new AiError('AI_INVALID_RESPONSE');
      return text;
    } catch (error) {
      if (signal.aborted) throw new AiError('AI_TIMEOUT');
      if (error instanceof AiError) throw error;
      throw new AiError('AI_UNAVAILABLE');
    }
  }
}
