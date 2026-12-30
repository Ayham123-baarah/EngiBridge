import { Inject, Injectable } from '@nestjs/common';
import { AiConfig } from './ai.config.js';
import { AiError } from './ai-errors.js';
import { AiRateLimit } from './ai-rate-limit.js';
import {
  AI_PROVIDER,
  type AiProvider,
  type StructuredResponse,
} from './providers/ai-provider.js';

@Injectable()
export class AiService {
  constructor(
    @Inject(AiConfig) private readonly config: AiConfig,
    @Inject(AI_PROVIDER) private readonly provider: AiProvider | null,
    @Inject(AiRateLimit) private readonly limits: AiRateLimit,
  ) {}

  // Internal only. Future features must derive userId from the verified session
  // and construct prompts server-side from their validated inputs.
  async generate(
    userId: string,
    prompt: string,
    response?: StructuredResponse,
  ): Promise<string> {
    if (!this.config.enabled) throw new AiError('AI_DISABLED');
    const provider = this.provider;
    if (!provider) throw new AiError('AI_UNAVAILABLE');
    if (
      !userId.trim() ||
      userId.length > 128 ||
      !prompt.trim() ||
      prompt.length > 16_000
    ) {
      throw new AiError('AI_INVALID_REQUEST');
    }
    return this.limits.run(userId, async () => {
      try {
        const result = response
          ? await provider.generate(prompt, response)
          : await provider.generate(prompt);
        if (
          typeof result !== 'string' ||
          !result.trim() ||
          result.length > 65_536
        ) {
          throw new AiError('AI_INVALID_RESPONSE');
        }
        return result.trim();
      } catch (error) {
        if (error instanceof AiError) throw error;
        throw new AiError('AI_UNAVAILABLE');
      }
    });
  }
}
