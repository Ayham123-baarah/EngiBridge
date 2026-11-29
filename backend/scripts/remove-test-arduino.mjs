// One-off cleanup of the explicitly identified local demo category.
import 'dotenv/config';
import { PrismaClient } from '../dist/generated/prisma/client.js';
import { PrismaPg } from '@prisma/adapter-pg';

const args = process.argv.slice(2);
if (args.length > 1 || (args.length === 1 && args[0] !== '--apply')) {
  throw new Error('Usage: node scripts/remove-test-arduino.mjs [--apply]');
}
const apply = args.includes('--apply');
if (process.env.NODE_ENV === 'production') throw new Error('Local cleanup only');
if (!process.env.DATABASE_URL) throw new Error('DATABASE_URL is required');
const url = new URL(process.env.DATABASE_URL);
if (!['localhost', '127.0.0.1', '[::1]'].includes(url.hostname) ||
    url.pathname !== '/engibridge_db') {
  throw new Error('Refusing cleanup outside the local engibridge_db database');
}
const prisma = new PrismaClient({adapter: new PrismaPg({connectionString: process.env.DATABASE_URL})});
try {
  await prisma.$transaction(async (tx) => {
    const category = await tx.catalogCategory.findUnique({
      where: {name: 'Arduino'},
      include: {subcategories: true},
    });
    if (!category) {
      console.log('Arduino category not found; no changes needed.');
      return;
    }
    const ids = category.subcategories.map(s => s.id);
    const references = {OR: [{categoryId: category.id}, {subcategoryId: {in: ids}}]};
    const components = await tx.catalogComponent.findMany({
      where: references,
      select: {id: true, name: true, supplierName: true, categoryId: true, subcategoryId: true,
        _count: {select: {favorites: true}}},
    });
    const listings = await tx.marketplaceListing.count({where: references});
    console.log(JSON.stringify({mode: apply ? 'APPLY' : 'DRY_RUN', category: category.name,
      subcategories: category.subcategories.map(s => s.name), components, listingReferences: listings}, null, 2));
    if (listings !== 0 || category.subcategories.some(s => s.name !== 'Arduino Boards') ||
        components.length > 1 ||
        components.some(c => c.name !== 'Arduino UNO R3' || c.supplierName !== 'Test Supplier' ||
          c.categoryId !== category.id || (c.subcategoryId !== null && !ids.includes(c.subcategoryId)))) {
      throw new Error('Unexpected references or data; no deletion performed');
    }
    if (!apply) return;
    if (components.length === 1) await tx.catalogComponent.delete({where: {id: components[0].id}});
    await tx.catalogSubcategory.deleteMany({where: {categoryId: category.id}});
    await tx.catalogCategory.delete({where: {id: category.id}});
    console.log('Removed only the Arduino demo category and its test product (including any favorites of that product).');
  }, {isolationLevel: 'Serializable'});
} finally {
  await prisma.$disconnect();
}
