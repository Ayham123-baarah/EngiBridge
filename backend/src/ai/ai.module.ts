import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module.js';
import { PrismaModule } from '../prisma/prisma.module.js';
import { AdvisorController } from './advisor.controller.js';
import { AdvisorRetrievalService } from './advisor-retrieval.service.js';
import { AdvisorService } from './advisor.service.js';
import { PlannerController } from './planner.controller.js';
import { PlannerService } from './planner.service.js';
import { AiConfig } from './ai.config.js';
import { AiRateLimit } from './ai-rate-limit.js';
import { AiService } from './ai.service.js';
import { AI_PROVIDER, type AiProvider } from './providers/ai-provider.js';
import { GeminiProvider } from './providers/gemini.provider.js';

@Module({
  imports: [AuthModule, PrismaModule],
  controllers: [AdvisorController, PlannerController],
  providers: [
    PlannerService,
    AdvisorService,
    AdvisorRetrievalService,
    AiConfig,
    {
      provide: AI_PROVIDER,
      inject: [AiConfig],
      useFactory(config: AiConfig): AiProvider | null {
        if (!config.enabled || !config.valid) return null;
        return GeminiProvider.fromEnvironment(config);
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
