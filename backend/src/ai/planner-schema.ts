import { levels } from './dto/advisor-request.dto.js';
import type { PlannerRequestDto } from './dto/planner-request.dto.js';

const phrase = { type: 'string' };
const integer = (maximum: number) => ({ type: 'integer', minimum: 1, maximum });
const list = <T>(items: T, minItems: number, maxItems: number) => ({
  type: 'array',
  items,
  minItems,
  maxItems,
});
const object = <T extends object>(properties: T) => ({
  type: 'object',
  additionalProperties: false,
  required: Object.keys(properties),
  properties,
});
export const modes = ['SOFTWARE', 'HARDWARE', 'MIXED'] as const;
export const maxParts = 8;
export const maxQuantity = 100;

export function plannerSchema(
  { durationWeeks, teamSize }: PlannerRequestDto,
  aliases: string[],
) {
  const week = integer(durationWeeks);
  const catalog = aliases.filter((alias) => alias.startsWith('C'));
  return object({
    objective: phrase,
    deliverable: phrase,
    approach: phrase,
    difficulty: { ...phrase, enum: levels },
    mode: { ...phrase, enum: modes },
    timeline: list(
      object({
        phase: phrase,
        startWeek: week,
        endWeek: week,
        objective: phrase,
        tasks: list(phrase, 1, 3),
        deliverable: phrase,
      }),
      Math.min(2, durationWeeks),
      Math.min(8, durationWeeks),
    ),
    team: list(
      object({ role: phrase, responsibility: phrase }),
      teamSize,
      teamSize,
    ),
    software: list(phrase, 0, 5),
    tools: list(phrase, 1, 5),
    skills: list(phrase, 1, 5),
    components: list(
      object({
        type: phrase,
        purpose: phrase,
        quantity: integer(maxQuantity),
        essential: { type: 'boolean' },
        specification: phrase,
        ...(catalog.length
          ? { catalogAlias: { ...phrase, enum: ['NONE', ...catalog] } }
          : {}),
      }),
      0,
      maxParts,
    ),
    tests: list(object({ procedure: phrase, acceptance: phrase }), 1, 4),
    risks: list(object({ risk: phrase, mitigation: phrase }), 1, 4),
    ...(aliases.length
      ? { sourceAliases: list({ ...phrase, enum: aliases }, 0, 3) }
      : {}),
  });
}
