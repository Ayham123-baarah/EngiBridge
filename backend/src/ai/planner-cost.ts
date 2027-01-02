import { Prisma } from '../generated/prisma/client.js';
import type { PrismaService } from '../prisma/prisma.service.js';
import { publicListingWhere } from '../marketplace/listing-moderation-policy.js';
import type { VerifiedSource } from './advisor-retrieval.service.js';
import { publicLabel } from './advisor-search.js';
import { AiError } from './ai-errors.js';
import type { ComponentRequirement } from './planner-response.js';

import { evidence, lookupTerms, type Metadata } from './planner-matching.js';
import { packSize } from './planner-packaging.js';

type Source = Exclude<VerifiedSource, { kind: 'PROJECT' }>;
type Product = Source & Partial<Metadata>;
export type Selection = {
  kind: Source['kind'];
  id: string;
  name: string;
  include: boolean;
};
type Row = {
  category?: { name: string } | null;
  subcategory?: { name: string } | null;
  description?: string;
  specifications?: string[];
};
const metadata = (row: Row) => ({
  category: row.category?.name,
  subcategory: row.subcategory?.name,
  description: row.description,
  specifications: row.specifications,
});
const fields = {
  id: true,
  description: true,
  specifications: true,
  category: { select: { name: true } },
  subcategory: { select: { name: true } },
} as const;

// Repricing reads only the displayed IDs. Generation searches by family and
// meaningful terms, with no database identifiers supplied by the provider.
export async function findProducts(
  db: PrismaService,
  parts: ComponentRequirement[],
  selections?: (Selection | null)[],
): Promise<Product[]> {
  if (!parts.length) return [];
  const ids = (kind: Source['kind']) =>
    selections?.flatMap((item) => (item?.kind === kind ? [item.id] : [])) ?? [];
  const terms = [...new Set(parts.flatMap(lookupTerms))];
  const filters = terms.map((contains) => ({
    contains,
    mode: 'insensitive' as const,
  }));
  // Group alternatives inside each relation. A separate relation filter
  // per alias makes Prisma generate dozens of redundant joins.
  const taxonomy = { is: { OR: filters.map((name) => ({ name })) } };
  const common = [
    {category:taxonomy},
    {subcategory:taxonomy},
    ...filters.map((description) => ({ description })),
    {
      specifications: {
        hasSome: terms.flatMap((t) => [
          t,
          t.toUpperCase(),
          t[0].toUpperCase() + t.slice(1),
        ]),
      },
    },
  ];
  const exact = parts.map((p) => ({
    equals: p.type,
    mode: 'insensitive' as const,
  }));
  const page = { take: 64, orderBy: { id: 'asc' as const } };
  try {
    const [catalog, market] = await Promise.all([
      db.catalogComponent.findMany({
        ...page,
        where: selections
          ? { id: { in: ids('CATALOG') } }
          : {
              OR: [
                ...[...exact, ...filters].map((name) => ({ name })),
                ...common,
              ],
            },
        select: { ...fields, name: true, priceNis: true },
      }),
      db.marketplaceListing.findMany({
        ...page,
        where: {
          ...publicListingWhere,
          ...(selections
            ? { id: { in: ids('MARKETPLACE') } }
            : {
                OR: [
                  ...[...exact, ...filters].map((title) => ({ title })),
                  ...common,
                ],
              }),
        },
        select: {
          ...fields,
          title: true,
          priceIls: true,
          quantityAvailable: true,
        },
      }),
    ]);
    const products: Product[] = [];
    for (const row of catalog) {
      const name = publicLabel(row.name, row.id);
      if (name)
        products.push({
          ...metadata(row),
          kind: 'CATALOG',
          id: row.id,
          name,
          priceNis: row.priceNis?.toFixed(2) ?? null,
        });
    }
    for (const row of market) {
      const name = publicLabel(row.title, row.id);
      if (name && row.quantityAvailable > 0)
        products.push({
          ...metadata(row),
          kind: 'MARKETPLACE',
          id: row.id,
          name,
          priceNis: row.priceIls.toFixed(2),
          quantityAvailable: row.quantityAvailable,
        });
    }
    return products;
  } catch {
    throw new AiError('AI_RETRIEVAL_UNAVAILABLE');
  }
}

function publicSource(product: Product): Source {
  const { id, name, priceNis } = product;
  return product.kind === 'CATALOG'
    ? { kind: 'CATALOG', id, name, priceNis }
    : {
        kind: 'MARKETPLACE',
        id,
        name,
        priceNis: product.priceNis,
        quantityAvailable: product.quantityAvailable,
      };
}

function match(
  part: ComponentRequirement,
  products: Product[],
  hint?: VerifiedSource,
  selection?: Selection | null,
) {
  const candidates = products.flatMap((record) => {
    if (
      selection !== undefined &&
      (!selection ||
        record.id !== selection.id ||
        record.kind !== selection.kind ||
        record.name !== selection.name)
    )
      return [];
    const result = evidence(part, record);
    if (!result) return [];
    const size = packSize(record);
    const units = size === null ? null : Math.ceil(part.quantity / size);
    const short =
      record.kind === 'MARKETPLACE' &&
      units !== null &&
      record.quantityAvailable < units;
    const suggested =
      hint?.kind === record.kind &&
      hint.id === record.id &&
      hint.name === record.name;
    const usable = !short && units !== null && record.priceNis !== null;
    return [{ ...result, record, size, units, short, suggested, usable }];
  });
  const best = candidates.sort(
    (a, b) =>
      Number(b.exact) - Number(a.exact) ||
      b.score - a.score ||
      Number(b.usable) - Number(a.usable) ||
      Number(b.suggested) - Number(a.suggested) ||
      Number(a.short) - Number(b.short),
  )[0];
  const product = best ? publicSource(best.record) : null;
  const status = !best ? 'NONE' : best.exact ? 'EXACT' : 'POSSIBLE';
  const reason = !best
    ? 'MISSING'
    : best.size === null
      ? 'UNKNOWN_PACK'
      : best.short
        ? 'INSUFFICIENT_STOCK'
        : product?.priceNis == null
          ? 'UNPRICED'
          : !best.exact && !selection?.include
            ? 'VERIFY_SPECS'
            : null;
  const subtotalNis =
    reason === null && product?.priceNis != null && best.units !== null
      ? new Prisma.Decimal(product.priceNis).mul(best.units).toFixed(2)
      : null;
  return {
    ...part,
    status,
    product,
    reason,
    subtotalNis,
    packSize: best?.size ?? null,
    purchaseUnits: best?.units ?? null,
  };
}

export function estimate(
  parts: ComponentRequirement[],
  products: Product[],
  budget?: number,
  selections?: (Selection | null)[],
  hints: (VerifiedSource | undefined)[] = [],
) {
  const components = parts.map((part, i) =>
    match(part, products, hints[i], selections?.[i]),
  );
  const required = components.filter((c) => c.essential);
  // Never charge the same record for multiple requirements or reuse its stock.
  const counted = new Set<string>();
  for (const line of [...required, ...components.filter((c) => !c.essential)]) {
    if (!line.product || line.subtotalNis === null) continue;
    const key = line.product.kind + ':' + line.product.id;
    if (counted.has(key)) throw new AiError('AI_INVALID_REQUEST');
    counted.add(key);
  }
  const provisional = required.some(
    (c) => c.status === 'POSSIBLE' && c.subtotalNis !== null,
  );
  const unresolved = required
    .filter((c) => c.subtotalNis === null)
    .map((c) => c.type);
  let known: Prisma.Decimal | null = null;
  for (const part of required) {
    if (part.subtotalNis !== null)
      known = (known ?? new Prisma.Decimal(0)).plus(part.subtotalNis);
  }
  const limit =
    budget === undefined ? null : new Prisma.Decimal(budget.toString());
  const complete = required.length > 0 && unresolved.length === 0;
  return {
    components,
    cost: {
      complete,
      unresolved,
      subtotalNis: known?.toFixed(2) ?? null,
      budgetNis: limit?.toFixed(2) ?? null,
      remainingNis: limit && known ? limit.minus(known).toFixed(2) : null,
      fitsBudget:
        complete && !provisional && limit && known ? known.lte(limit) : null,
    },
  };
}
