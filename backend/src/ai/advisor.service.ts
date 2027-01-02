import { Inject, Injectable } from '@nestjs/common';
import { AiService } from './ai.service.js';
import { buildAdvisorPrompt } from './advisor.prompt.js';
import { advisorSchema } from './advisor-schema.js';
import {
  parseAdvisorResponse,
  type AdvisorResponse,
} from './advisor-response.js';
import {
  AdvisorRetrievalService,
  type SelectedSource,
} from './advisor-retrieval.service.js';
import type { AdvisorRequestDto } from './dto/advisor-request.dto.js';

@Injectable()
export class AdvisorService {
  constructor(
    @Inject(AiService) private readonly ai: AiService,
    @Inject(AdvisorRetrievalService)
    private readonly retrieval: AdvisorRetrievalService,
  ) {}

  async advise(
    userId: string,
    student: AdvisorRequestDto,
  ): Promise<AdvisorResponse> {
    // Keep the ID mapping local to this request, including across concurrent calls.
    let selected: SelectedSource[] = [];
    const output = await this.ai.generate(userId, async () => {
      selected = await this.retrieval.retrieve(student);
      const context = selected.map((s) => s.context);
      return {
        prompt: buildAdvisorPrompt(student, context),
        response: {
          jsonSchema: advisorSchema(
            student.durationWeeks,
            context.map((s) => s.alias),
          ),
        },
      };
    });
    const parsed = parseAdvisorResponse(output, student, selected.length > 0);
    const verified = await this.retrieval.verify(
      selected,
      parsed.flatMap((i) => i.sourceAliases),
    );
    const ideas = parsed.map(({ sourceAliases, ...idea }) => ({
      ...idea,
      sources: sourceAliases.flatMap((alias) => verified.get(alias) ?? []),
    }));
    const grounded = ideas.some((idea) => idea.sources.length > 0);
    return {
      language: student.language,
      grounded,
      groundingStatus: grounded
        ? 'VERIFIED_REFERENCES'
        : selected.length
          ? 'CONTEXT_ONLY'
          : 'NO_MATCHES',
      ideas,
    };
  }
}
