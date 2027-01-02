import { isUUID } from 'class-validator';
import { AiError } from '../ai-errors.js';
import { maxParts, maxQuantity } from '../planner-schema.js';
import type { Selection } from '../planner-cost.js';

function invalid(): never {
  throw new AiError('AI_INVALID_REQUEST');
}
function object(value: unknown, keys: string[]) {
  if (
    !value ||
    typeof value !== 'object' ||
    Array.isArray(value) ||
    Object.keys(value).length !== keys.length ||
    !keys.every((k) => Object.hasOwn(value, k))
  )
    invalid();
  return value as Record<string, unknown>;
}
function label(value: unknown, max = 200) {
  if (
    typeof value !== 'string' ||
    !value.trim() ||
    value.length > max ||
    /[\p{Cc}\p{Cf}]/u.test(value)
  )
    invalid();
  return value;
}

// The client can select a public record, never submit prices, pack sizes,
// match statuses or availability. All of those are derived again.
export function parseEstimateRequest(body: unknown) {
  const { components, budgetNis } = object(body, ['components', 'budgetNis']);
  if (
    !Array.isArray(components) ||
    !components.length ||
    components.length > maxParts
  )
    invalid();
  if (
    budgetNis !== null &&
    (typeof budgetNis !== 'number' ||
      !Number.isFinite(budgetNis) ||
      budgetNis < 0 ||
      budgetNis > 100000 ||
      Number(budgetNis.toFixed(2)) !== budgetNis)
  )
    invalid();
  const selections: (Selection | null)[] = [];
  const parts = components.map((item: unknown) => {
    const { type, purpose, specification, essential, quantity, product } =
      object(item, [
        'type',
        'purpose',
        'specification',
        'essential',
        'quantity',
        'product',
      ]);
    if (
      typeof essential !== 'boolean' ||
      typeof quantity !== 'number' ||
      !Number.isInteger(quantity) ||
      quantity < 1 ||
      quantity > maxQuantity
    )
      invalid();
    if (product === null) selections.push(null);
    else {
      const { kind, id, name, include } = object(product, [
        'kind',
        'id',
        'name',
        'include',
      ]);
      if (
        (kind !== 'CATALOG' && kind !== 'MARKETPLACE') ||
        typeof include !== 'boolean' ||
        (kind === 'MARKETPLACE' && !isUUID(id))
      )
        invalid();
      selections.push({
        kind,
        id: label(id, 120),
        name: label(name, 120),
        include,
      });
    }
    return {
      type: label(type, 100),
      purpose: label(purpose),
      specification: label(specification),
      essential,
      quantity,
    };
  });
  if (
    !parts.some((p) => p.essential) ||
    new Set(parts.map((p) => p.type.toLowerCase())).size !== parts.length
  )
    invalid();
  return { parts, selections, budget: budgetNis ?? undefined };
}
