import { Inject, Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import {
  AdvisorRetrievalService,
  type SelectedSource,
} from './advisor-retrieval.service.js';
import { AiService } from './ai.service.js';
import type { PlannerRequestDto } from './dto/planner-request.dto.js';
import { estimate, findProducts } from './planner-cost.js';
import { buildPlannerPrompt } from './planner.prompt.js';
import { parsePlannerResponse } from './planner-response.js';
import { plannerSchema } from './planner-schema.js';
import { plannerHints } from './planner-matching.js';
import { parseEstimateRequest } from './dto/planner-estimate.dto.js';

@Injectable()
export class PlannerService {
  constructor(
    @Inject(AiService) private readonly ai: AiService,
    @Inject(AdvisorRetrievalService)
    private readonly retrieval: AdvisorRetrievalService,
    @Inject(PrismaService) private readonly db: PrismaService,
  ) {}

  async reprice(body: unknown) {
    const { parts, selections, budget } = parseEstimateRequest(body);
    return estimate(
      parts,
      await findProducts(this.db, parts, selections),
      budget,
      selections,
    );
  }

  async plan(userId: string, student: PlannerRequestDto) {
    let selected: SelectedSource[] = [];
    const aliases = () => selected.map((s) => s.context.alias);
    const output = await this.ai.generate(userId, async () => {
      selected = await this.retrieval.retrieve({
        major: student.major,
        skills: student.skills,
        interests: [
          ...plannerHints(
            [
              student.title,
              student.description,
              ...(student.skills ?? []),
            ].join(' '),
          ),
          student.title,
          student.description,
        ],
      });
      return {
        prompt: buildPlannerPrompt(
          student,
          selected.map((s) => s.context),
        ),
        response: { jsonSchema: plannerSchema(student, aliases()) },
      };
    });
    const { sourceAliases, catalogAliases, components, ...plan } =
      parsePlannerResponse(output, student, aliases());
    const [verified, products] = await Promise.all([
      this.retrieval.verify(selected, [
        ...sourceAliases,
        ...catalogAliases.flatMap((alias) => alias ?? []),
      ]),
      findProducts(this.db, components),
    ]);
    return {
      ...plan,
      title: student.title.trim(),
      language: student.language,
      estimatedWeeks: student.durationWeeks,
      ...estimate(
        components,
        products,
        student.budgetNis,
        undefined,
        catalogAliases.map((alias) =>
          alias ? verified.get(alias) : undefined,
        ),
      ),
      sources: sourceAliases.flatMap((alias) => verified.get(alias) ?? []),
    };
  }
}
