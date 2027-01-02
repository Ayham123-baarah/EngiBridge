import { exactObject, invalid, text } from './advisor-response.js';
import { levels } from './dto/advisor-request.dto.js';
import type { PlannerRequestDto } from './dto/planner-request.dto.js';
import { modes, plannerSchema, maxQuantity } from './planner-schema.js';

function phrase(value: unknown, limit = 200) {
  const clean = text(value, limit);
  if (
    /\b(?:supplier|guaranteed compatible|fully compatible|guaranteed compatibility|mains|wall outlet|(?:110|120|220|230|240)\s*v(?:ac|olts?)?)\b|مورد المكونات|توافق مضمون|متوافق تمام|التيار المنزلي|كهرباء المنزل|(?:220|230|٢٢٠|٢٣٠)\s*فولت/iu.test(
      clean,
    )
  )
    invalid();
  return clean;
}

function integer(value: unknown, max: number) {
  if (
    typeof value !== 'number' ||
    !Number.isInteger(value) ||
    value < 1 ||
    value > max
  )
    invalid();
  return value;
}

function entries<T>(
  value: unknown,
  { minItems, maxItems }: { minItems: number; maxItems: number },
  parse: (item: unknown) => T,
) {
  if (
    !Array.isArray(value) ||
    value.length < minItems ||
    value.length > maxItems
  )
    invalid();
  const items = value.map(parse);
  if (
    new Set(items.map((item) => JSON.stringify(item).toLowerCase())).size !==
    items.length
  )
    invalid();
  return items;
}

export function parsePlannerResponse(
  output: string,
  student: PlannerRequestDto,
  aliases: string[],
) {
  if (output.length > 32000) invalid();
  let data: unknown;
  try {
    data = JSON.parse(output);
  } catch {
    invalid();
  }
  const schema = plannerSchema(student, aliases);
  const plan = exactObject(data, schema.required);
  const fields = schema.properties;
  const difficulty = levels.find((level) => level === plan.difficulty);
  const mode = modes.find((value) => value === plan.mode);
  if (!difficulty || !mode) invalid();
  const script = student.language === 'ar' ? /\p{Script=Arabic}/u : /[a-z]/i;
  function sentence(value: unknown) {
    const result = phrase(value);
    if (!script.test(result)) invalid();
    return result;
  }
  let next = 1;
  const timeline = entries(plan.timeline, fields.timeline, (item) => {
    const step = exactObject(item, fields.timeline.items.required);
    const startWeek = integer(step.startWeek, student.durationWeeks);
    const endWeek = integer(step.endWeek, student.durationWeeks);
    if (startWeek !== next || endWeek < startWeek) invalid();
    next = endWeek + 1;
    return {
      phase: phrase(step.phase, 100),
      startWeek,
      endWeek,
      objective: sentence(step.objective),
      tasks: entries(step.tasks, fields.timeline.items.properties.tasks, (v) =>
        phrase(v),
      ),
      deliverable: phrase(step.deliverable),
    };
  });
  if (next !== student.durationWeeks + 1) invalid();

  const catalogAliases: (string | undefined)[] = [];
  const components = entries(plan.components, fields.components, (item) => {
    const part = exactObject(item, fields.components.items.required);
    const choices = fields.components.items.properties.catalogAlias?.enum;
    if (
      choices &&
      (typeof part.catalogAlias !== 'string' ||
        !choices.includes(part.catalogAlias))
    )
      invalid();
    catalogAliases.push(
      typeof part.catalogAlias === 'string' && part.catalogAlias !== 'NONE'
        ? part.catalogAlias
        : undefined,
    );
    if (typeof part.essential !== 'boolean') invalid();
    return {
      type: phrase(part.type, 100),
      purpose: phrase(part.purpose),
      specification: phrase(part.specification),
      essential: part.essential,
      quantity: integer(part.quantity, maxQuantity),
    };
  });
  const keys = components.map((c) => c.type.toLowerCase().replace(/\s+/g, ' '));
  if (new Set(keys).size !== keys.length) invalid();
  const software = entries(plan.software, fields.software, (v) =>
    phrase(v, 100),
  );
  if (
    (mode === 'SOFTWARE'
      ? components.length > 0
      : !components.some((c) => c.essential)) ||
    (mode === 'HARDWARE' ? software.length > 0 : !software.length)
  )
    invalid();

  const sourceAliases = fields.sourceAliases
    ? entries(plan.sourceAliases, fields.sourceAliases, (v) => {
        if (typeof v !== 'string' || !aliases.includes(v)) invalid();
        return v;
      })
    : [];
  return {
    objective: sentence(plan.objective),
    deliverable: sentence(plan.deliverable),
    approach: sentence(plan.approach),
    difficulty,
    mode,
    timeline,
    components,
    catalogAliases,
    software,
    sourceAliases,
    tools: entries(plan.tools, fields.tools, (v) => phrase(v, 100)),
    skills: entries(plan.skills, fields.skills, (v) => phrase(v, 100)),
    team: entries(plan.team, fields.team, (item) => {
      const member = exactObject(item, fields.team.items.required);
      return {
        role: phrase(member.role, 100),
        responsibility: sentence(member.responsibility),
      };
    }),
    tests: entries(plan.tests, fields.tests, (item) => {
      const test = exactObject(item, fields.tests.items.required);
      return {
        procedure: phrase(test.procedure),
        acceptance: phrase(test.acceptance),
      };
    }),
    risks: entries(plan.risks, fields.risks, (item) => {
      const risk = exactObject(item, fields.risks.items.required);
      return { risk: phrase(risk.risk), mitigation: phrase(risk.mitigation) };
    }),
  };
}

export type ComponentRequirement = ReturnType<
  typeof parsePlannerResponse
>['components'][number];
