// Synthetic development catalog; no supplier exports, images, or user data.
import 'dotenv/config';
import { PrismaClient } from '../dist/generated/prisma/client.js';
import { PrismaPg } from '@prisma/adapter-pg';

const apply = process.argv.includes('--apply');
if (process.argv.slice(2).some(arg => arg !== '--apply')) throw new Error('Usage: node scripts/seed-demo-catalog.mjs [--apply]');
const categories = [
  { name: 'Development boards', sub: 'Microcontrollers', parts: [['DEMO-BOARD-01','Microcontroller development board'],['DEMO-BOARD-02','Wireless development board']] },
  { name: 'Sensors', sub: 'Distance and environment', parts: [['DEMO-SENSOR-01','Ultrasonic distance sensor'],['DEMO-SENSOR-02','Temperature sensor']] },
  { name: 'Actuators', sub: 'Motors', parts: [['DEMO-MOTOR-01','DC motor'],['DEMO-MOTOR-02','Servo motor']] },
  { name: 'Passive components', sub: 'Resistors and capacitors', parts: [['DEMO-PASSIVE-01','10 kOhm resistor'],['DEMO-PASSIVE-02','100 nF capacitor']] },
];
const counts = { categories: categories.length, subcategories: categories.length, components: categories.reduce((n,c)=>n+c.parts.length,0) };
console.log(JSON.stringify({ mode: apply ? 'APPLY' : 'DRY_RUN', ...counts }, null, 2));
if (apply) {
  if (process.env.NODE_ENV === 'production') throw new Error('Demo seed is forbidden in production');
  if (!process.env.DATABASE_URL) throw new Error('DATABASE_URL is required');
  const url = new URL(process.env.DATABASE_URL);
  if (!['localhost','127.0.0.1','[::1]'].includes(url.hostname) ||
      !/^\/engibridge_(demo|seed_test|ci_test|dev)$/.test(url.pathname)) {
    throw new Error('Use a dedicated local engibridge_demo, engibridge_seed_test, engibridge_ci_test or engibridge_dev database');
  }
  const prisma = new PrismaClient({ adapter: new PrismaPg({ connectionString: process.env.DATABASE_URL }) });
  try {
    await prisma.$transaction(async tx => {
      const existing = await Promise.all([tx.catalogCategory.count(),tx.catalogSubcategory.count(),tx.catalogComponent.count()]);
      if (existing.some(Boolean)) throw new Error('Target catalog must be empty; refusing to overwrite');
      for (const [sortOrder, group] of categories.entries()) {
        const category = await tx.catalogCategory.create({data:{name:group.name,sortOrder}});
        const subcategory = await tx.catalogSubcategory.create({data:{name:group.sub,categoryId:category.id}});
        for (const [id,name] of group.parts) {
          await tx.catalogComponent.create({data:{id,name,categoryId:category.id,subcategoryId:subcategory.id,
            description:'Synthetic example for local development only.',imageUrl:null}});
        }
      }
      const actual = await Promise.all([tx.catalogCategory.count(),tx.catalogSubcategory.count(),tx.catalogComponent.count()]);
      if (actual[0]!==counts.categories || actual[1]!==counts.subcategories || actual[2]!==counts.components) throw new Error('Seed count mismatch');
    },{isolationLevel:'Serializable'});
    console.log('Demo catalog verified. No users or listings were created.');
  } finally { await prisma.$disconnect(); }
}
