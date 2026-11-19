// Non-destructive local merge of public catalog snapshots exported from legacy Supabase.
// Default mode is a dry run; use --apply only after reviewing counts and making a PostgreSQL backup.
// It never connects to or changes Supabase.
import 'dotenv/config';
import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { PrismaClient } from '../dist/generated/prisma/client.js';
import { PrismaPg } from '@prisma/adapter-pg';

const folder = resolve('./import-data');
const apply = process.argv.includes('--apply');
const int = (value, field) => {
  const number = Number(value);
  if (!Number.isSafeInteger(number) || number < 1) throw new Error('Invalid ' + field);
  return number;
};
const name = (value, field) => {
  const result = String(value ?? '').trim();
  if (!result) throw new Error('Missing ' + field);
  return result;
};
const load = async (table) => {
  const rows = JSON.parse(await readFile(resolve(folder, table + '.json'), 'utf8'));
  if (!Array.isArray(rows)) throw new Error(table + ' must be a JSON array');
  return rows;
};
const [categories, subcategories, components] = await Promise.all([
  load('engi_catalog_categories'),
  load('engi_catalog_subcategories'),
  load('engi_catalog_components'),
]);

const categoryByOldId = new Map();
const subcategoryByOldId = new Map();
const categoryNames = new Set();
const subcategoryNames = new Set();
const componentIds = new Set();
for (const row of categories) {
  const id = int(row.id, 'category id');
  const key = name(row.name, 'category name');
  if (categoryByOldId.has(id) || categoryNames.has(key)) throw new Error('Duplicate category: ' + key);
  categoryByOldId.set(id, row);
  categoryNames.add(key);
}
for (const row of subcategories) {
  const id = int(row.id, 'subcategory id');
  const parent = int(row.category_id, 'subcategory category_id');
  const key = name(row.name, 'subcategory name');
  if (!categoryByOldId.has(parent)) throw new Error('Missing category for subcategory ' + id);
  const compound = parent + ':' + key;
  if (subcategoryByOldId.has(id) || subcategoryNames.has(compound)) {
    throw new Error('Duplicate subcategory: ' + compound);
  }
  subcategoryByOldId.set(id, row);
  subcategoryNames.add(compound);
}
for (const row of components) {
  const id = name(row.catalog_id, 'component catalog_id');
  if (componentIds.has(id)) throw new Error('Duplicate component id: ' + id);
  componentIds.add(id);
  const cat = row.category_id == null ? null : int(row.category_id, 'component category_id');
  const sub = row.subcategory_id == null ? null : int(row.subcategory_id, 'component subcategory_id');
  if (cat != null && !categoryByOldId.has(cat)) throw new Error('Missing category for ' + id);
  if (sub != null) {
    const parent = subcategoryByOldId.get(sub);
    if (!parent || cat == null || int(parent.category_id, 'parent category') !== cat) {
      throw new Error('Subcategory does not belong to component category: ' + id);
    }
  }
}

if (!process.env.DATABASE_URL) throw new Error('DATABASE_URL is required');
const prisma = new PrismaClient({
  adapter: new PrismaPg({ connectionString: process.env.DATABASE_URL }),
});
try {
  const [existingCategories, existingSubcategories, existingComponents] = await Promise.all([
    prisma.catalogCategory.findMany(),
    prisma.catalogSubcategory.findMany(),
    prisma.catalogComponent.findMany({ select: { id: true, name: true } }),
  ]);
  const categoryByName = new Map(existingCategories.map(x => [x.name, x]));
  const existingCategoryById = new Map(existingCategories.map(x => [x.id, x]));
  const subcategoryKeys = new Set(existingSubcategories.map(x => x.categoryId + ':' + x.name));
  const existingComponentById = new Map(existingComponents.map(x => [x.id, x]));
  let newCategories = 0;
  let newSubcategories = 0;
  let newComponents = 0;
  let matchingComponents = 0;
  for (const row of categories) {
    if (!categoryByName.has(row.name)) newCategories++;
  }
  for (const row of subcategories) {
    const parentName = categoryByOldId.get(int(row.category_id, 'category_id')).name;
    const existingParent = categoryByName.get(parentName);
    if (!existingParent || !subcategoryKeys.has(existingParent.id + ':' + row.name)) newSubcategories++;
  }
  for (const row of components) {
    const existing = existingComponentById.get(row.catalog_id);
    if (!existing) newComponents++;
    else if (existing.name === row.name) matchingComponents++;
    else throw new Error('Conflicting component ID: ' + row.catalog_id + '. No changes made.');
  }
  const planned = {
    mode: apply ? 'APPLY' : 'DRY_RUN',
    source: { categories: categories.length, subcategories: subcategories.length, components: components.length },
    current: { categories: existingCategories.length, subcategories: existingSubcategories.length, components: existingComponents.length },
    additions: { categories: newCategories, subcategories: newSubcategories, components: newComponents },
    alreadyPresentComponents: matchingComponents,
  };
  console.log(JSON.stringify(planned, null, 2));
  if (!apply) {
    console.log('Dry run only. No database changes made.');
    process.exit(0);
  }

  await prisma.$transaction(async (tx) => {
    // Resolve category/subcategory IDs by their names; never copy legacy numeric IDs
    // into a local database that may already use those numbers.
    const categoryIds = new Map();
    for (const row of categories) {
      const existing = await tx.catalogCategory.findUnique({ where: { name: row.name } });
      const resolved = existing ?? await tx.catalogCategory.create({
        data: { name: row.name, sortOrder: Number(row.sort_order ?? 0) },
      });
      categoryIds.set(int(row.id, 'category id'), resolved.id);
    }
    const subcategoryIds = new Map();
    for (const row of subcategories) {
      const categoryId = categoryIds.get(int(row.category_id, 'subcategory category_id'));
      const existing = await tx.catalogSubcategory.findUnique({
        where: { categoryId_name: { categoryId, name: row.name } },
      });
      const resolved = existing ?? await tx.catalogSubcategory.create({
        data: { categoryId, name: row.name },
      });
      subcategoryIds.set(int(row.id, 'subcategory id'), resolved.id);
    }
    for (const row of components) {
      const existing = await tx.catalogComponent.findUnique({
        where: { id: row.catalog_id }, select: { name: true },
      });
      if (existing) {
        if (existing.name !== row.name) throw new Error('Conflicting component: ' + row.catalog_id);
        continue; // Never overwrite an existing component.
      }
      await tx.catalogComponent.create({ data: {
        id: row.catalog_id,
        name: row.name,
        categoryId: row.category_id == null ? null : categoryIds.get(int(row.category_id, 'category id')),
        subcategoryId: row.subcategory_id == null ? null : subcategoryIds.get(int(row.subcategory_id, 'subcategory id')),
        priceNis: row.price_nis == null ? null : String(row.price_nis),
        imageUrl: row.image_url || null,
        description: String(row.description ?? ''),
        supplierName: String(row.supplier_name ?? ''),
        supplierProductUrl: row.supplier_product_url || null,
        featured: row.featured === true,
      } });
    }
  }, { timeout: 120000 });
  const counts = await Promise.all([
    prisma.catalogCategory.count(), prisma.catalogSubcategory.count(),
    prisma.catalogComponent.count(),
  ]);
  console.log('Merge complete. Local category/subcategory/component counts: ' + counts.join(' / '));
  console.log('Legacy Supabase source was not modified.');
} finally {
  await prisma.$disconnect();
}
