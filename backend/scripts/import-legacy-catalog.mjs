// Offline import of authorized local catalog JSON snapshots.
// This tool is not part of normal startup. It reads local files only.
import 'dotenv/config';
import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { PrismaClient } from '../dist/generated/prisma/client.js';
import { PrismaPg } from '@prisma/adapter-pg';

const args = process.argv.slice(2);
const paths = args.filter(arg => !arg.startsWith('--'));
if (paths.length !== 1 || args.some(arg => arg.startsWith('--') && arg !== '--apply')) {
  throw new Error('Usage: node scripts/import-legacy-catalog.mjs <local-folder> [--apply]');
}
const folder = resolve(paths[0]);
const apply = args.includes('--apply');

async function readRows(name) {
  const text = await readFile(resolve(folder, name + '.json'), 'utf8');
  const parsed = JSON.parse(text);
  if (!Array.isArray(parsed)) throw new Error(name + '.json must contain a JSON array');
  return parsed;
}
const [cats, subs, parts] = await Promise.all([
  readRows('engi_catalog_categories'),
  readRows('engi_catalog_subcategories'),
  readRows('engi_catalog_components'),
]);
const int = (v, label) => {
  const n = Number(v);
  if (!Number.isSafeInteger(n) || n < 1) throw new Error('Invalid ' + label);
  return n;
};
const str = (v, label) => {
  const s = String(v ?? '').trim();
  if (!s) throw new Error('Missing ' + label);
  return s;
};
const categoryIds = new Set(cats.map(x => int(x.id, 'category id')));
const subcategoryIds = new Set(subs.map(x => int(x.id, 'subcategory id')));
const subcategoryParents = new Map(subs.map(x => [int(x.id, 'subcategory id'), int(x.category_id, 'subcategory category')]));
if (categoryIds.size !== cats.length || subcategoryIds.size !== subs.length) {
  throw new Error('Duplicate category/subcategory ids');
}
for (const sub of subs) {
  if (!categoryIds.has(int(sub.category_id, 'subcategory.category_id'))) {
    throw new Error('Subcategory references a missing category');
  }
}
const componentIds = new Set();
for (const row of parts) {
  const id = str(row.catalog_id, 'catalog_id');
  if (componentIds.has(id)) throw new Error('Duplicate component id: ' + id);
  componentIds.add(id);
  if (row.category_id != null && !categoryIds.has(int(row.category_id, 'component category'))) {
    throw new Error('Component references missing category: ' + id);
  }
  if (row.subcategory_id != null && !subcategoryIds.has(int(row.subcategory_id, 'component subcategory'))) {
    throw new Error('Component references missing subcategory: ' + id);
  }
  if (row.subcategory_id != null && (row.category_id == null || subcategoryParents.get(int(row.subcategory_id, 'subcategory id')) !== int(row.category_id, 'category id'))) {
    throw new Error('Component subcategory does not belong to category: ' + id);
  }
}
console.log(JSON.stringify({
  sourceFolder: folder,
  categories: cats.length, subcategories: subs.length, components: parts.length,
  mode: apply ? 'IMPORT' : 'DRY_RUN',
}, null, 2));
if (!apply) {
  console.log('Dry run only. Add --apply after reviewing source counts and backup.');
  process.exit(0);
}
if (!process.env.DATABASE_URL) throw new Error('DATABASE_URL must be set');
const prisma = new PrismaClient({
  adapter: new PrismaPg({ connectionString: process.env.DATABASE_URL }),
});
try {
  await prisma.$transaction(async tx => {
    const [existingCats, existingSubs, existingParts] = await Promise.all([
      tx.catalogCategory.count(), tx.catalogSubcategory.count(), tx.catalogComponent.count(),
    ]);
    if (existingCats || existingSubs || existingParts) {
      throw new Error('Target catalog is not empty. Refusing to overwrite existing data.');
    }
    for (const row of cats) {
      await tx.catalogCategory.create({ data: {
        id: int(row.id, 'category id'),
        name: str(row.name, 'category name'),
        sortOrder: Number(row.sort_order ?? 0),
      } });
    }
    for (const row of subs) {
      await tx.catalogSubcategory.create({ data: {
        id: int(row.id, 'subcategory id'),
        categoryId: int(row.category_id, 'subcategory category'),
        name: str(row.name, 'subcategory name'),
      } });
    }
    for (const row of parts) {
      await tx.catalogComponent.create({ data: {
        id: str(row.catalog_id, 'catalog id'),
        name: str(row.name, 'component name'),
        categoryId: row.category_id == null ? null : int(row.category_id, 'category id'),
        subcategoryId: row.subcategory_id == null ? null : int(row.subcategory_id, 'subcategory id'),
        priceNis: row.price_nis == null ? null : String(row.price_nis),
        imageUrl: row.image_url || null,
        description: String(row.description ?? ''),
        supplierName: String(row.supplier_name ?? ''),
        supplierProductUrl: row.supplier_product_url || null,
        featured: row.featured === true,
      } });
    }
  }, { timeout: 120000 });
  // Explicit legacy IDs require realigning serial sequences.
  if (cats.length) {
    await prisma.$queryRaw`SELECT setval(pg_get_serial_sequence('"CatalogCategory"', 'id'),
      (SELECT MAX("id") FROM "CatalogCategory"), true)`;
  }
  if (subs.length) {
    await prisma.$queryRaw`SELECT setval(pg_get_serial_sequence('"CatalogSubcategory"', 'id'),
      (SELECT MAX("id") FROM "CatalogSubcategory"), true)`;
  }
  const counts = await Promise.all([
    prisma.catalogCategory.count(), prisma.catalogSubcategory.count(),
    prisma.catalogComponent.count(),
  ]);
  if (counts[0] !== cats.length || counts[1] !== subs.length || counts[2] !== parts.length) {
    throw new Error('Count mismatch after import; investigate before using catalog');
  }
  console.log('Import verified with exact source/target row counts.');
} finally {
  await prisma.$disconnect();
}
