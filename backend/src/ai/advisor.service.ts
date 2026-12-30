import { Inject, Injectable } from '@nestjs/common';
import { AiService } from './ai.service.js';
import { buildAdvisorPrompt } from './advisor.prompt.js';
import { advisorSchema } from './advisor-schema.js';
import { parseAdvisorResponse } from './advisor-response.js';
import type { AdvisorRequestDto } from './dto/advisor-request.dto.js';

@Injectable()
export class AdvisorService {
  constructor(@Inject(AiService) private readonly ai: AiService) {}

  async advise(userId: string, student: AdvisorRequestDto) {
    const prompt = buildAdvisorPrompt(student);
    const output = await this.ai.generate(userId, prompt, {
      jsonSchema: advisorSchema(student.durationWeeks),
    });
    return parseAdvisorResponse(output, student);
  }
}
