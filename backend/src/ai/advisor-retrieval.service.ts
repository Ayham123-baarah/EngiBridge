import { Inject, Injectable } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import { publicProjectWhere } from '../projects/project-moderation-policy.js';
import { publicListingWhere } from '../marketplace/listing-moderation-policy.js';
import { AiError } from './ai-errors.js';
import { publicLabel, relevance, searchTerms } from './advisor-search.js';
import type { AdvisorRequestDto } from './dto/advisor-request.dto.js';

export const contextLimit = 3000;
const candidateLimit = 24;
const category = { select: { name: true } };
const componentFields = {
  id: true,
  description: true,
  specifications: true,
  category,
  subcategory: category,
} as const;

type Kind = 'PROJECT' | 'CATALOG' | 'MARKETPLACE';
export interface AdvisorContext {
  alias: string;
  kind: Kind;
  name: string;
  category?: string;
  matches: string[];
}
export interface SelectedSource {
  id: string;
  context: AdvisorContext;
}

export type VerifiedSource = { id: string; name: string } & (
  | { kind: 'PROJECT' }
  | { kind: 'CATALOG'; priceNis: string | null }
  | { kind: 'MARKETPLACE'; priceNis: string; quantityAvailable: number }
);

type Candidate = {
  kind: Kind;
  id: string;
  name: string;
  category: { name: string } | null;
  subcategory?: { name: string } | null;
  technical: string[];
  description: string;
};

function compareKeys(a: string, b: string) {
  return a < b ? -1 : a > b ? 1 : 0;
}

function selectContext(rows: Candidate[], terms: string[][]) {
  const ranked = rows.flatMap((row) => {
    const name = publicLabel(row.name, row.id);
    if (!name) return [];
    const labels = [row.subcategory, row.category].flatMap((item) =>
      item ? (publicLabel(item.name, row.id) ?? []) : [],
    );
    const { score, matches } = relevance(
      terms,
      name,
      labels.join(' '),
      row.technical,
      row.description,
    );
    return score
      ? [
          {
            id: row.id,
            kind: row.kind,
            name,
            category: labels[0],
            score,
            matches,
          },
        ]
      : [];
  });
  ranked.sort(
    (a, b) =>
      b.score - a.score ||
      compareKeys(a.kind, b.kind) ||
      compareKeys(a.id, b.id),
  );
  const counts = { PROJECT: 0, CATALOG: 0, MARKETPLACE: 0 };
  const selected: SelectedSource[] = [];
  let size = 2; // JSON brackets
  for (const { id, kind, name, category, matches } of ranked) {
    if (selected.some((s) => s.context.kind === kind && s.id === id)) continue;
    const alias = kind[0] + (counts[kind] + 1);
    const context = { alias, kind, name, category, matches };
    const length = JSON.stringify(context).length + (selected.length ? 1 : 0);
    if (size + length > contextLimit) continue;
    size += length;
    counts[kind]++;
    selected.push({ id, context });
    if (selected.length === 12) break;
  }
  return selected;
}

@Injectable()
export class AdvisorRetrievalService {
  constructor(@Inject(PrismaService) private readonly db: PrismaService) {}

  async retrieve(student: AdvisorRequestDto): Promise<SelectedSource[]> {
    const terms = searchTerms(student);
    if (!terms.length) return [];
    const words = terms.flat();
    const filters = words.map((contains) => ({
      contains,
      mode: 'insensitive' as const,
    }));
    // Prisma string-array membership is case-sensitive.
    const values = [
      ...new Set(
        words.flatMap((word) => [
          word,
          word.toUpperCase(),
          word[0].toUpperCase() + word.slice(1),
        ]),
      ),
    ];
    const componentFilters = [
      ...filters.flatMap((filter) => [
        { description: filter },
        { category: { name: filter } },
        { subcategory: { name: filter } },
      ]),
      { specifications: { hasSome: values } },
    ];
    const page = { take: candidateLimit, orderBy: { id: 'asc' as const } };
    try {
      const [projects, catalog, market] = await Promise.all([
        this.db.project.findMany({
          ...page,
          where: {
            ...publicProjectWhere,
            OR: [
              ...filters.flatMap((filter) => [
                { title: filter },
                { shortDescription: filter },
                { processor: filter },
                { category: { name: filter } },
              ]),
              { technologies: { hasSome: values } },
            ],
          },
          select: {
            id: true,
            title: true,
            shortDescription: true,
            technologies: true,
            processor: true,
            category,
          },
        }),
        this.db.catalogComponent.findMany({
          ...page,
          where: {
            OR: [...filters.map((name) => ({ name })), ...componentFilters],
          },
          select: { ...componentFields, name: true },
        }),
        this.db.marketplaceListing.findMany({
          ...page,
          where: {
            ...publicListingWhere,
            OR: [...filters.map((title) => ({ title })), ...componentFilters],
          },
          select: { ...componentFields, title: true },
        }),
      ]);
      return selectContext(
        [
          ...projects.map((p) => ({
            ...p,
            kind: 'PROJECT' as const,
            name: p.title,
            description: p.shortDescription,
            technical: [p.processor, ...p.technologies.slice(0, 11)],
          })),
          ...catalog.map((c) => ({
            ...c,
            kind: 'CATALOG' as const,
            technical: c.specifications,
          })),
          ...market.map((m) => ({
            ...m,
            kind: 'MARKETPLACE' as const,
            name: m.title,
            technical: m.specifications,
          })),
        ],
        terms,
      );
    } catch {
      throw new AiError('AI_RETRIEVAL_UNAVAILABLE');
    }
  }

  // Resolve only aliases issued in this request. Never query by model-supplied IDs.
  async verify(
    selected: SelectedSource[],
    cited: string[],
  ): Promise<Map<string, VerifiedSource>> {
    const used = selected.filter((s) => cited.includes(s.context.alias));
    const ids = (kind: Kind) =>
      used.filter((s) => s.context.kind === kind).map((s) => s.id);
    const projects = ids('PROJECT'),
      catalog = ids('CATALOG'),
      listings = ids('MARKETPLACE');
    const verified = new Map<string, VerifiedSource>();
    function attach(source: VerifiedSource) {
      const entry = used.find(
        (s) => s.context.kind === source.kind && s.id === source.id,
      );
      if (!entry) return;
      const name = publicLabel(source.name, source.id);
      if (name && name === entry.context.name)
        verified.set(entry.context.alias, { ...source, name });
    }
    try {
      const [p, c, m] = await Promise.all([
        projects.length
          ? this.db.project.findMany({
              where: { ...publicProjectWhere, id: { in: projects } },
              take: projects.length,
              select: { id: true, title: true },
            })
          : [],
        catalog.length
          ? this.db.catalogComponent.findMany({
              where: { id: { in: catalog } },
              take: catalog.length,
              select: { id: true, name: true, priceNis: true },
            })
          : [],
        listings.length
          ? this.db.marketplaceListing.findMany({
              where: { ...publicListingWhere, id: { in: listings } },
              take: listings.length,
              select: {
                id: true,
                title: true,
                priceIls: true,
                quantityAvailable: true,
              },
            })
          : [],
      ]);
      for (const row of p)
        attach({ kind: 'PROJECT', id: row.id, name: row.title });
      for (const row of c)
        attach({
          kind: 'CATALOG',
          id: row.id,
          name: row.name,
          priceNis: row.priceNis?.toFixed(2) ?? null,
        });
      for (const row of m)
        attach({
          kind: 'MARKETPLACE',
          id: row.id,
          name: row.title,
          priceNis: row.priceIls.toFixed(2),
          quantityAvailable: row.quantityAvailable,
        });
      return verified;
    } catch {
      throw new AiError('AI_RETRIEVAL_UNAVAILABLE');
    }
  }
}
