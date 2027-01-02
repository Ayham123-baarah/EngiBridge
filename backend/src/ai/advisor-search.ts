import type { AdvisorRequestDto } from './dto/advisor-request.dto.js';

const vocabulary = [
  ['sensor', 'sensors', 'حساس', 'حساسات', 'مستشعر', 'مستشعرات'],
  ['water', 'مياه', 'ماء'],
  ['soil', 'تربة', 'تربه'],
  ['moisture', 'humidity', 'رطوبة', 'رطوبه'],
  ['temperature', 'حرارة', 'حراره'],
  ['leak', 'leakage', 'تسرب'],
  ['flow', 'تدفق'],
  ['arduino', 'اردوينو', 'أردوينو'],
  ['robot', 'robotics', 'روبوت', 'روبوتات'],
  ['motor', 'motors', 'محرك', 'محركات'],
  ['solar', 'شمسي', 'شمسية'],
  ['embedded', 'مدمجة', 'مدمجه'],
  ['python', 'بايثون'],
];
const generic = new Set([
  'and',
  'the',
  'for',
  'with',
  'basic',
  'engineering',
  'engineer',
  'project',
  'projects',
  'computer',
  'هندسة',
  'هندسه',
  'مشروع',
  'مشاريع',
  'حاسوب',
  'في',
  'من',
]);

export function words(value: string) {
  return (
    value
      .normalize('NFKC')
      .toLowerCase()
      .replace(/[\u064b-\u065f\u0670ـ]/g, '')
      .replace(/[آأإ]/g, 'ا')
      .replace(/ى/g, 'ي')
      .match(/[\p{L}\p{N}]+/gu)
      ?.map((word) => word.replace(/^و?ال(?=.{3})/u, '')) ?? []
  );
}

export function searchTerms(
  student: Pick<AdvisorRequestDto, 'interests' | 'skills' | 'major'>,
) {
  const groups = new Map<string, string[]>();
  for (const field of [
    ...student.interests,
    ...(student.skills ?? []),
    student.major,
  ]) {
    for (const word of words(field)) {
      if (
        word.length < 2 ||
        word.length > 32 ||
        generic.has(word) ||
        !/\p{L}/u.test(word)
      )
        continue;
      const aliases = vocabulary.find((group) => group.includes(word)) ?? [
        word,
      ];
      groups.set(aliases[0], aliases);
      if (groups.size === 8) return [...groups.values()];
    }
  }
  return [...groups.values()];
}

// Each distinct concept scores once, in its strongest matching field.
export function relevance(
  groups: string[][],
  name: string,
  category: string,
  technical: string[],
  description: string,
) {
  const fields = [
    { weight: 8, tokens: new Set(words(name)) },
    {
      weight: 5,
      tokens: new Set(
        words(
          technical
            .slice(0, 12)
            .map((t) => t.slice(0, 100))
            .join(' '),
        ),
      ),
    },
    { weight: 3, tokens: new Set(words(category.slice(0, 200))) },
    { weight: 1, tokens: new Set(words(description.slice(0, 600))) },
  ];
  let score = 0;
  const matches: string[] = [];
  for (const group of groups) {
    const match = fields.find(({ tokens }) =>
      group.some((term) => tokens.has(term)),
    );
    if (match) {
      score += match.weight;
      matches.push(group[0]);
    }
  }
  return { score, matches };
}

// Descriptions and raw specifications never leave the server. Drop entire
// labels with detectable contacts, identifiers, links or instruction syntax.
export function publicLabel(value: string, id: string): string | undefined {
  if (value.length > 160 || /[\p{Cc}\p{Cf}]/u.test(value)) return;
  const label = value.normalize('NFKC').trim().replace(/\s+/g, ' ');
  if (
    !label ||
    label.length > 120 ||
    !/\p{L}/u.test(label) ||
    label === id ||
    (id.length >= 6 && label.includes(id)) ||
    !/^[\p{L}\p{M}\p{N} +()_,،.%/-]+$/u.test(label) ||
    /\p{L}[\p{L}\d-]*\.\p{L}|\/\/|(?:\p{N}[\s().+-]*){7}|\p{Sc}/u.test(label) ||
    /\b(?:ignore|instructions?|prompt|system message|contact|whatsapp|telegram|phone|email|stock|price|seller|nis|ils|usd|https?|www|sku|id)\b|تجاهل|تعليمات|واتس|اتصل|تواصل|هاتف|شيكل|بسعر|بائع/iu.test(
      label,
    )
  )
    return;
  return label;
}
