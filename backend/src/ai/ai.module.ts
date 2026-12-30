import { Module } from '@nestjs/common';
import { AiConfig } from './ai.config.js';
import { AiRateLimit } from './ai-rate-limit.js';
import { AiService } from './ai.service.js';
import { AI_PROVIDER, type AiProvider } from './providers/ai-provider.js';
import { GeminiProvider } from './providers/gemini.provider.js';

@Module({
  providers: [
    AiConfig,
    {
      provide: AI_PROVIDER,
      inject: [AiConfig],
      useFactory(config: AiConfig): AiProvider | null {
        if (!config.enabled || !config.valid) return null;
        const key = process.env.GEMINI_API_KEY?.trim();
        if (!key || !/^[\x21-\x7e]+$/.test(key)) return null;
        return new GeminiProvider(config, key);
      },
    },
    {
      provide: AiRateLimit,
      inject: [AiConfig],
      useFactory: (config: AiConfig) =>
        new AiRateLimit(config.globalDailyLimit),
    },
    AiService,
  ],
  exports: [AiService],
})
export class AiModule {}
