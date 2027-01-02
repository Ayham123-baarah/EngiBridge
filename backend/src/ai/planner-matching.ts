import { relevance, searchTerms, words } from './advisor-search.js';
import type { ComponentRequirement } from './planner-response.js';

// Families identify alternatives, never electrical equivalence. Keep product
// evidence separate from descriptions that may mention compatible accessories.
const families = {
  board: [
    'microcontroller',
    'microcontrollers',
    'mcu',
    'arduino',
    'اردوينو',
    'أردوينو',
    'متحكم',
    'متحكمات',
    'esp32',
    'esp8266',
    'rp2040',
  ],
  buzzer: [
    'buzzer',
    'buzzers',
    'beeper',
    'piezoelectric buzzer',
    'طنان',
    'جرس',
    'صفارة',
    'صافرة',
    'بازر',
  ],
  resistor: ['resistor', 'resistors', 'مقاومة', 'مقاومات', 'مقاوم', 'مقاومه'],
  led: ['led', 'leds', 'ليد', 'دايود ضوئي', 'ثنائي باعث للضوء'],
  jumper: [
    'jumper',
    'jumpers',
    'dupont',
    'جامبر',
    'اسلاك توصيل',
    'أسلاك توصيل',
    'اسلاك ربط',
  ],
  water: [
    'water',
    'liquid',
    'leak',
    'flood',
    'مياه',
    'ماء',
    'تسرب',
    'سائل',
    'سوائل',
  ],
};
type Family = keyof typeof families;
const normalize = (s: string) => words(s).join(' ');
const has = (value: string, terms: string[]) =>
  terms.some((term) =>
    (' ' + value + ' ').includes(' ' + normalize(term) + ' '),
  );
const sensor = [
  'sensor',
  'sensors',
  'detector',
  'probe',
  'switch',
  'حساس',
  'حساسات',
  'مستشعر',
  'مستشعرات',
  'كاشف',
  'مجس',
];
const accessory =
  /\b(?:shield|case|enclosure|holder|adapter|cover|socket|mount|driver|cable|charger|tester|assortment)\b|غطاء|حامل|علبة حماية/;
const generic = new Set([
  'module',
  'modules',
  'board',
  'boards',
  'development',
  'component',
  'status',
  'indicator',
  'active',
  'current',
  'limiting',
  'electronic',
  'digital',
  'analog',
  'وحدة',
  'لوحة',
  'موديول',
  'حالة',
]);
function family(value: string): Family | undefined {
  if(accessory.test(value)||has(value,['display','strip','matrix','flow','temperature','pump','شاشة','تدفق','حرارة','مضخة']))return;
  if (has(value, families.water) && has(value, sensor)) return 'water';
  // Where the name contains multiple concepts prefer the component over
  // incidental terms such as "for Arduino" or an on-board indicator.
  for (const name of [
    'jumper',
    'resistor',
    'buzzer',
    'led',
    'board',
  ] as const) {
    if (has(value, families[name])) return name;
  }
  if (has(value, ['development board', 'لوحة تطوير'])) return 'board';
}

export interface Metadata {
  name: string;
  category?: string;
  subcategory?: string;
  specifications?: string[];
  description?: string;
}

function terms(value: string) {
  return searchTerms({ interests: [value], major: '' }).filter(
    (g) => !generic.has(g[0]),
  );
}

// Prioritize explicit hardware concepts before long prose consumes the
// Advisor's eight-concept context budget.
export function plannerHints(brief: string) {
  const text = normalize(brief);
  return (Object.keys(families) as Family[])
    .filter((f) => has(text, families[f]))
    .map((f) => (f === 'board' ? (text.match(/\b(?:esp32|esp8266|rp2040)\b/)?.[0]??'arduino') : families[f][0]));
}

export function lookupTerms(part: ComponentRequirement) {
  const kind = family(normalize(part.type));
  const models=normalize(part.specification).match(/\b[a-z]{2,}\d+[a-z\d]*\b/g)??[];
  return [...(kind ? families[kind] : terms(part.type).flat().slice(0, 12)),...models.slice(0,3)];
}

function resistances(text: string) {
  // Compare explicit single values and common ranges in ohms.
  const values: number[] = [];
  const normalized = text
    .toLowerCase()
    .replace(/[٠-٩]/g, (d) => String(d.charCodeAt(0) - 1632));
  for (const match of normalized.matchAll(
    /(\d+(?:\.\d+)?)\s*(?:[-–]\s*(\d+(?:\.\d+)?)\s*)?(k|كيلو)?\s*(?:ω|ohms?\b|أوم|اوم)/gu,
  )) {
    const factor = match[3] ? 1000 : 1;
    values.push(Number(match[1]) * factor);
    if (match[2]) values.push(Number(match[2]) * factor);
  }
  return values;
}

export function evidence(part: ComponentRequirement, record: Metadata) {
  const type = normalize(part.type);
  const name = normalize(record.name);
  const specs =
    record.specifications?.slice(0, 12).map((s) => s.slice(0, 100)) ?? [];
  const technical = normalize(specs.join(' '));
  const category = normalize(record.category ?? '');
  const sub = normalize(record.subcategory ?? '');
  const description = (record.description ?? '').slice(0, 600);
  const details = normalize(description);
  const requirement = normalize(part.type + ' ' + part.specification);
  const actual = [name, technical, details].join(' ');
  const exact =
    record.name.normalize('NFKC').toLowerCase().trim().replace(/\s+/g, ' ') ===
    part.type.normalize('NFKC').toLowerCase().trim().replace(/\s+/g, ' ');
  const kind = family(type);
  const groups = terms(part.type);
  const titleScore = relevance(groups, record.name, '', [], '');
  const specScore = relevance(
    terms(part.specification),
    record.name,
    category + ' ' + sub,
    specs,
    description,
  );

  if (kind === 'resistor') {
    const requested = resistances(part.type + ' ' + part.specification);
    const given = resistances([record.name, ...specs, description].join(' '));
    if (
      requested.length &&
      given.length &&
      !given.some(
        (v) => v >= Math.min(...requested) && v <= Math.max(...requested),
      )
    )
      return;
  }
  if (kind==='buzzer'||kind==='led') {
    const volts=(s:string)=>[...s.matchAll(/(\d+(?:\.\d+)?)\s*(?:v(?:olts?)?\b|فولت)/giu)].map(m=>Number(m[1]));
    const wanted=volts(part.type+' '+part.specification);
    const found=volts([record.name,...specs].join(' '));
    if(wanted.length&&found.length&&!wanted.some(v=>found.includes(v)))return;
  }
  if (
    kind === 'buzzer' &&
    ((has(requirement, ['active', 'نشط']) &&
      has(name + ' ' + technical, ['passive', 'سلبي'])) ||
      (has(requirement, ['passive', 'سلبي']) &&
        has(name + ' ' + technical, ['active', 'نشط'])))
  )
    return;
  if (kind === 'board') {
    const ids =
      requirement.match(
        /\b(?:uno|nano|mega|r[34]|atmega\d+\w*|esp\d+\w*|rp\d+|stm32\w*)\b/g,
      ) ?? [];
    if (ids.length && !ids.some((id) => has(actual, [id]))) return;
    for (const pattern of [
      /\b(?:uno|nano|mega)\b/g,
      /\br[34]\b/g,
      /\b(?:atmega\d+\w*|esp\d+\w*|rp\d+|stm32\w*)\b/g,
    ]) {
      const wanted = requirement.match(pattern);
      if (
        wanted &&
        pattern.test(name + ' ' + technical) &&
        !has(name + ' ' + technical, wanted)
      )
        return;
    }
    if (
      has(requirement, ['arduino', 'اردوينو']) &&
      !has(actual + ' ' + sub, ['arduino', 'اردوينو'])
    )
      return;
  }

  if (exact) return { exact, score: 1000 };
  if (kind && accessory.test(name)) return;
  let score = 0;
  if (kind) {
    const aliases = families[kind];
    const named = has(name, aliases);
    const classified = has(sub, aliases) || has(category, aliases);
    const supported = has(details, aliases) || has(technical, aliases);
    switch (kind) {
      case 'board':
        if(has(name,['sensor','relay','motor','led','buzzer','display','battery','supply','breadboard','حساس','بطارية']))return;
        if (!(
          (named || classified || supported) &&
          (has(name, [
            'board',
            'microcontroller',
            'mcu',
            'لوحة',
            'متحكم',
            'esp32',
            'esp8266',
          ]) ||
            has(sub, ['boards', 'microcontrollers', 'لوحات', 'متحكمات']) ||
            (named && has(name, ['uno', 'nano', 'mega'])) ||
            (classified &&
              has(details, [
                'development board',
                'microcontroller',
                'لوحة تطوير',
              ])))
        ))
          return;
        break;
      case 'water':
        if (
          has(name, [
            'temperature',
            'flow',
            'humidity',
            'moisture',
            'soil',
            'pump',
            'valve',
            'مضخة',
            'حرارة',
            'تدفق',
            'رطوبة',
            'تربة',
          ])
        )
          return;
        if (!(
          (named || has(sub, aliases) || has(technical, aliases)) &&
          (has(name, sensor) || has(sub, sensor) || has(category, sensor))
        ))
          return;
        break;
      case 'led':
        if (
          has(name + ' ' + sub, [
            'display',
            'displays',
            'strip',
            'matrix',
            'screen',
            'panel',
            'sensor',
            'board',
            'lamp',
            'شاشة',
            'شاشات',
            'شريط',
          ])
        )
          return;
        if (!named && !(classified && supported)) return;
        break;
      default:
        if(kind==='resistor'&&has(name,['potentiometer','photoresistor','thermistor','variable','adjustable','متغيرة']))return;
        if (!named && !(classified && supported)) return;
    }
    score = (named ? 20 : 0) + (classified ? 8 : 0) + (supported ? 4 : 0);
  } else {
    // For unknown families keep the strict meaningful-token rule. A common
    // word like "module" by itself cannot identify a usable product.
    if (!groups.length || titleScore.matches.length !== groups.length||
      (accessory.test(name)&&!accessory.test(type))) return;
  }
  return { exact, score: score + titleScore.score + specScore.score };
}
