import { AiError } from './ai-errors.js';
import { componentLimit, ideaCount, phraseLimit } from './advisor-schema.js';
import {
  levels,
  type AdvisorRequestDto,
  type Level,
} from './dto/advisor-request.dto.js';

export interface AdvisorIdea {
  title: string;
  summary: string;
  fit: string;
  difficulty: Level;
  requiredSkills: string[];
  estimatedWeeks: number;
  componentTypes: string[];
  challenges: string[];
  risks: string[];
}

export interface AdvisorResponse {
  language: AdvisorRequestDto['language'];
  grounded: false;
  ideas: AdvisorIdea[];
}

function invalid(): never {
  throw new AiError('AI_INVALID_RESPONSE');
}

function exactObject(value: unknown, keys: string[]): Record<string, unknown> {
  if (
    !value ||
    typeof value !== 'object' ||
    Array.isArray(value) ||
    Object.keys(value).length !== keys.length ||
    !keys.every((key) => Object.hasOwn(value, key))
  )
    invalid();
  return value as Record<string, unknown>;
}

// No record references or commerce fields in this phase. Also reject obvious
// attempts to place links, identifiers or marketplace claims in free text.
// Exempt standalone framework names only during domain detection. A host
// prefix, domain suffix, URL path or scheme must still trigger rejection.
const framework =
  /(?<![\p{L}\p{N}_./-])(?:node|vue)\.js(?=$|[\s,;!)\]]|\.(?:\s|$))/giu;
const link = /https?:|www\.|mailto:|:\/\/|@|[\p{L}\d-]+\.\p{L}{2,}/iu;
const markup = /[<>](?!=?\s*[+-]?\p{N})/u;
const recordReference =
  /engi\s*bridge|\bid\b(?!\s+badges?\b)|\b(?:uuid|sku)\b|(?:project|product|listing|component)[\s_-]*(?:id\b|#\s*\d)|[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}|(?:معرّ?ف|رقم) (?:المشروع|المنتج)/iu;
const commerce =
  /\p{Sc}|\b(?:seller|vendor|price|available for sale|sold by|NIS|ILS|USD|EUR)\b|\bcosts?\s*[:=]?\s*\p{N}|شيكل|دولار|سعر|بائع|متوفر للبيع/iu;
const inventoryClaim =
  /\b(?:in|out of|no|limited)\s+stock\b|\bstock\b\s*(?:[:=]|\p{N}|is\b|available\b|unavailable\b|remaining\b)|\p{N}+\s*(?:units?|items?)?\s*(?:left|available|in stock)\b|(?:في|نفد|نفاد)\s+المخزون|مخزون\s*(?:[:=\p{N}]|متوفر|محدود)|(?:متوفر|متبقي)\s*\p{N}/iu;

function text(value: unknown, max = 80): string {
  if (
    typeof value !== 'string' ||
    value.length > max ||
    !/\p{L}/u.test(value) ||
    /[\p{Cc}\p{Cf}]/u.test(value)
  )
    invalid();
  const clean = value.normalize('NFKC').trim();
  if (
    clean.length > max ||
    link.test(clean.replace(framework, 'framework')) ||
    markup.test(clean) ||
    recordReference.test(clean) ||
    commerce.test(clean) ||
    inventoryClaim.test(clean)
  )
    invalid();
  return clean;
}

function list(value: unknown, min = 1, max = phraseLimit): string[] {
  if (!Array.isArray(value) || value.length < min || value.length > max)
    invalid();
  const items = value.map((item) => text(item));
  if (new Set(items).size !== items.length) invalid();
  return items;
}

function parseIdea(value: unknown, student: AdvisorRequestDto): AdvisorIdea {
  const idea = exactObject(value, [
    'title',
    'summary',
    'fit',
    'difficulty',
    'requiredSkills',
    'estimatedWeeks',
    'componentTypes',
    'challenges',
    'risks',
  ]);
  const difficulty = levels.find((level) => level === idea.difficulty);
  const weeks = idea.estimatedWeeks;
  if (
    !difficulty ||
    typeof weeks !== 'number' ||
    !Number.isInteger(weeks) ||
    weeks < 1 ||
    weeks > student.durationWeeks
  )
    invalid();
  const summary = text(idea.summary, 240);
  const fit = text(idea.fit, 240);
  // Allow technical abbreviations in either language.
  const script = student.language === 'ar' ? /\p{Script=Arabic}/u : /[a-z]/i;
  if (!script.test(summary) || !script.test(fit)) invalid();
  return {
    title: text(idea.title),
    summary,
    fit,
    difficulty,
    requiredSkills: list(idea.requiredSkills),
    estimatedWeeks: weeks,
    componentTypes: list(idea.componentTypes, 0, componentLimit),
    challenges: list(idea.challenges),
    risks: list(idea.risks),
  };
}

export function parseAdvisorResponse(
  output: string,
  student: AdvisorRequestDto,
): AdvisorResponse {
  if (output.length > 12_000) invalid();
  let data: unknown;
  try {
    data = JSON.parse(output);
  } catch {
    invalid();
  }
  const { ideas } = exactObject(data, ['ideas']);
  if (!Array.isArray(ideas) || ideas.length !== ideaCount) invalid();
  const parsed = ideas.map((idea) => parseIdea(idea, student));
  for (const field of ['title', 'summary'] as const) {
    const distinct = new Set(
      parsed.map((idea) =>
        idea[field].toLowerCase().replace(/[\s\p{P}]+/gu, ''),
      ),
    );
    if (distinct.size !== ideaCount) invalid();
  }
  return { language: student.language, grounded: false, ideas: parsed };
}
