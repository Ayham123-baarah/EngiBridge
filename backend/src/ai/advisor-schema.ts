import { levels } from './dto/advisor-request.dto.js';

export const ideaCount = 3;
export const componentLimit = 6;
export const phraseLimit = 3;
export const citationLimit = 3;

function phrases(minItems: number, maxItems: number) {
  return { type: 'array', minItems, maxItems, items: { type: 'string' } };
}

// Only the model-authored fields belong here. The server supplies language
// and grounding status after independently checking the response.
export function advisorSchema(durationWeeks: number, aliases: string[] = []) {
  const properties = {
    title: { type: 'string' },
    summary: { type: 'string' },
    fit: { type: 'string' },
    difficulty: { type: 'string', enum: levels },
    requiredSkills: phrases(1, phraseLimit),
    estimatedWeeks: { type: 'integer', minimum: 1, maximum: durationWeeks },
    componentTypes: phrases(0, componentLimit),
    challenges: phrases(1, phraseLimit),
    risks: phrases(1, phraseLimit),
    ...(aliases.length
      ? {
          sourceAliases: {
            type: 'array',
            minItems: 0,
            maxItems: citationLimit,
            items: { type: 'string', enum: aliases },
          },
        }
      : {}),
  };
  return {
    type: 'object',
    additionalProperties: false,
    required: ['ideas'],
    properties: {
      ideas: {
        type: 'array',
        minItems: ideaCount,
        maxItems: ideaCount,
        items: {
          type: 'object',
          additionalProperties: false,
          required: Object.keys(properties),
          properties,
        },
      },
    },
  };
}
