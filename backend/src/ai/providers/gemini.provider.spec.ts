import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { AiConfig } from '../ai.config.js';
import { GeminiProvider } from './gemini.provider.js';

const key = 'fixture-only-secret';
function reply(parts: unknown, finishReason = 'STOP') {
  return Response.json({ candidates: [{ finishReason, content: { parts } }] });
}

describe('GeminiProvider', () => {
  const http = vi.fn<typeof fetch>();
  let provider: GeminiProvider;

  beforeEach(() => {
    vi.stubGlobal('fetch', http.mockReset());
    vi.stubEnv('AI_MODEL', 'model-fixture.1');
    vi.stubEnv('AI_MAX_OUTPUT_TOKENS', '512');
    vi.stubEnv('AI_TIMEOUT_MS', '2500');
    provider = new GeminiProvider(new AiConfig(), key);
  });

  afterEach(() => {
    vi.restoreAllMocks();
    vi.unstubAllGlobals();
    vi.unstubAllEnvs();
  });

  it('sends the key only in the header and joins final text without thought parts', async () => {
    const timeout = vi.spyOn(AbortSignal, 'timeout');
    http.mockResolvedValueOnce(
      reply([
        { text: 'private', thought: true },
        { text: 'Hello ' },
        { text: 'world', thought: false },
      ]),
    );
    await expect(provider.generate('question')).resolves.toBe('Hello world');
    expect(timeout).toHaveBeenCalledWith(2500);
    expect(http).toHaveBeenCalledExactlyOnceWith(
      'https://generativelanguage.googleapis.com/v1beta/models/model-fixture.1:generateContent',
      {
        method: 'POST',
        redirect: 'error',
        headers: { 'Content-Type': 'application/json', 'x-goog-api-key': key },
        signal: expect.any(AbortSignal),
        body: JSON.stringify({
          contents: [{ parts: [{ text: 'question' }] }],
          generationConfig: { maxOutputTokens: 512 },
        }),
      },
    );
    expect(JSON.stringify(provider)).not.toContain(key);
  });

  it.each([400, 401, 403, 429, 500, 503])(
    'sanitizes HTTP %i without retrying',
    async (status) => {
      http.mockResolvedValueOnce(
        new Response('private provider details ' + key, { status }),
      );
      const failure = await provider
        .generate('text')
        .catch((error: unknown) => error);
      expect(failure).toMatchObject({
        status: 503,
        response: {
          code: status === 429 ? 'AI_PROVIDER_LIMITED' : 'AI_UNAVAILABLE',
        },
      });
      expect(JSON.stringify(failure)).not.toContain(key);
      expect(JSON.stringify(failure)).not.toContain('private provider details');
      expect(http).toHaveBeenCalledTimes(1);
    },
  );

  it('maps network failures without leaking details', async () => {
    http.mockRejectedValueOnce(new TypeError(key));
    await expect(provider.generate('text')).rejects.toMatchObject({
      status: 503,
      response: {
        code: 'AI_UNAVAILABLE',
        message: 'AI is temporarily unavailable.',
      },
    });
    expect(http).toHaveBeenCalledTimes(1);
  });

  it('aborts a pending fetch at the deadline without a retry', async () => {
    const controller = new AbortController();
    vi.spyOn(AbortSignal, 'timeout').mockReturnValue(controller.signal);
    http.mockImplementationOnce(
      (_url, init) =>
        new Promise((_resolve, reject) => {
          init?.signal?.addEventListener('abort', () => reject(new Error(key)));
        }),
    );
    const result = provider.generate('text');
    controller.abort();
    await expect(result).rejects.toMatchObject({
      status: 504,
      response: { code: 'AI_TIMEOUT' },
    });
    expect(http).toHaveBeenCalledTimes(1);
  });

  it.each([
    ['empty', () => new Response(null)],
    ['invalid UTF-8', () => new Response(new Uint8Array([255]))],
    ['incomplete JSON', () => new Response('{"candidates":')],
    [
      'oversized envelope',
      () =>
        reply([
          { thought: true, text: 'a'.repeat(512 * 1024) },
          { text: 'ok' },
        ]),
    ],
    ['missing candidates', () => Response.json({})],
    ['no candidates', () => Response.json({ candidates: [] })],
    [
      'missing finish reason',
      () =>
        Response.json({
          candidates: [{ content: { parts: [{ text: 'partial' }] } }],
        }),
    ],
    ['truncated', () => reply([{ text: 'partial' }], 'MAX_TOKENS')],
    ['blocked', () => reply([{ text: 'blocked' }], 'SAFETY')],
    ['missing parts', () => reply(null)],
    ['empty parts', () => reply([])],
    ['invalid part', () => reply([{ text: 'ok' }, null])],
    ['non-text part', () => reply([{ text: 42 }])],
    [
      'invalid thought marker',
      () => reply([{ text: 'hidden', thought: 'true' }]),
    ],
    ['only thoughts', () => reply([{ thought: true, text: 'hidden' }])],
    ['whitespace', () => reply([{ text: ' ' }])],
    ['echoed credential', () => reply([{ text: key }])],
  ] as const)('rejects %s responses', async (_label, response) => {
    http.mockResolvedValueOnce(response());
    await expect(provider.generate('text')).rejects.toMatchObject({
      status: 502,
      response: { code: 'AI_INVALID_RESPONSE' },
    });
    expect(http).toHaveBeenCalledTimes(1);
  });
});
