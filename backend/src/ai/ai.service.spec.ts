import { Test } from '@nestjs/testing';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { AiModule } from './ai.module.js';
import { AiService } from './ai.service.js';
import { AI_PROVIDER, type AiProvider } from './providers/ai-provider.js';

describe('AiModule and AiService', () => {
  const http = vi.fn<typeof fetch>();
  beforeEach(() => {
    vi.stubGlobal('fetch', http.mockReset());
    for (const name of [
      'AI_ENABLED',
      'AI_MODEL',
      'AI_PROVIDER',
      'AI_TIMEOUT_MS',
      'AI_MAX_OUTPUT_TOKENS',
      'AI_GLOBAL_DAILY_LIMIT',
      'GEMINI_API_KEY',
      'GEMINI_THINKING_LEVEL',
    ]) {
      vi.stubEnv(name, undefined);
    }
  });
  afterEach(() => {
    vi.unstubAllGlobals();
    vi.unstubAllEnvs();
  });

  async function createService(provider?: AiProvider) {
    const builder = Test.createTestingModule({ imports: [AiModule] });
    if (provider) builder.overrideProvider(AI_PROVIDER).useValue(provider);
    const module = await builder.compile();
    return module.get(AiService);
  }

  it.each([undefined, 'false', '1', 'TRUE'])(
    'is disabled for AI_ENABLED=%s',
    async (flag) => {
      vi.stubEnv('AI_ENABLED', flag);
      const generate = vi.fn<AiProvider['generate']>();
      const service = await createService({ generate });
      await expect(service.generate('user', 'prompt')).rejects.toMatchObject({
        status: 503,
        response: { code: 'AI_DISABLED' },
      });
      expect(generate).not.toHaveBeenCalled();
    },
  );

  it.each([
    ['GEMINI_API_KEY', undefined],
    ['GEMINI_API_KEY', '  '],
    ['GEMINI_API_KEY', 'bad\nheader'],
    ['AI_PROVIDER', 'other'],
    ['GEMINI_THINKING_LEVEL', 'unlimited'],
    ['AI_MODEL', '../invalid'],
    ['AI_MODEL', ''],
    ['AI_TIMEOUT_MS', 'NaN'],
    ['AI_TIMEOUT_MS', '120001'],
    ['AI_MAX_OUTPUT_TOKENS', '0'],
    ['AI_MAX_OUTPUT_TOKENS', '8193'],
    ['AI_GLOBAL_DAILY_LIMIT', '1.5'],
    ['AI_GLOBAL_DAILY_LIMIT', '10001'],
  ])('starts but refuses calls for invalid %s', async (name, value) => {
    vi.stubEnv('AI_ENABLED', 'true');
    vi.stubEnv('GEMINI_API_KEY', 'fixture-key');
    vi.stubEnv(name, value);
    const service = await createService();
    await expect(service.generate('user', 'prompt')).rejects.toMatchObject({
      status: 503,
      response: { code: 'AI_UNAVAILABLE' },
    });
    expect(http).not.toHaveBeenCalled();
  });

  it('binds Gemini with default settings and enforces the configured process limit', async () => {
    vi.stubEnv('AI_ENABLED', 'true');
    vi.stubEnv('GEMINI_API_KEY', 'fixture-key');
    vi.stubEnv('AI_GLOBAL_DAILY_LIMIT', '1');
    http.mockResolvedValueOnce(
      Response.json({
        candidates: [
          {
            finishReason: 'STOP',
            content: { parts: [{ text: 'ok' }] },
          },
        ],
      }),
    );
    const service = await createService();
    await expect(service.generate('a', 'prompt')).resolves.toBe('ok');
    expect(http).toHaveBeenCalledWith(
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-helium:generateContent',
      expect.objectContaining({
        body: expect.stringContaining('"maxOutputTokens":1024'),
      }),
    );
    await expect(service.generate('b', 'prompt')).rejects.toMatchObject({
      status: 429,
    });
    expect(http).toHaveBeenCalledTimes(1);
  });

  it('validates inputs before consuming quota and validates fake provider output', async () => {
    vi.stubEnv('AI_ENABLED', 'true');
    const generate = vi
      .fn<AiProvider['generate']>()
      .mockResolvedValueOnce('  ')
      .mockResolvedValueOnce('a'.repeat(65_537))
      .mockResolvedValueOnce('  result  ');
    const service = await createService({ generate });
    for (const [id, prompt] of [
      ['', 'text'],
      ['a'.repeat(129), 'text'],
      ['a', ' '],
      ['a', 'a'.repeat(16_001)],
    ]) {
      await expect(service.generate(id, prompt)).rejects.toMatchObject({
        status: 400,
      });
    }
    expect(generate).not.toHaveBeenCalled();
    for (let i = 0; i < 2; i++) {
      await expect(service.generate('a', 'text')).rejects.toMatchObject({
        status: 502,
        response: { code: 'AI_INVALID_RESPONSE' },
      });
    }
    await expect(service.generate('a', 'text')).resolves.toBe('result');
    expect(generate).toHaveBeenCalledWith('text');
    expect(http).not.toHaveBeenCalled();
  });

  it('sanitizes unexpected fake provider exceptions and releases the slot', async () => {
    vi.stubEnv('AI_ENABLED', 'true');
    const generate = vi
      .fn<AiProvider['generate']>()
      .mockRejectedValueOnce(new Error('private details'))
      .mockResolvedValueOnce('ok');
    const service = await createService({ generate });
    await expect(service.generate('a', 'text')).rejects.toMatchObject({
      status: 503,
      response: {
        code: 'AI_UNAVAILABLE',
        message: 'AI is temporarily unavailable.',
      },
    });
    await expect(service.generate('a', 'text')).resolves.toBe('ok');
  });
});
