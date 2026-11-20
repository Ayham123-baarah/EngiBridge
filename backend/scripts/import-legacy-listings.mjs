// One-time import of verified legacy seller listings belonging to the OWNER email.
// Reads sanitized offline snapshot; never connects to Supabase.
// Dry run by default. --apply requires a PostgreSQL backup and existing OWNER account.
import 'dotenv/config';
import { readFile } from 'node:fs/promises';
import { PrismaClient } from '../dist/generated/prisma/client.js';
import { PrismaPg } from '@prisma/adapter-pg';

const rows = JSON.parse(await readFile(new URL('../import-data/legacy_marketplace_listings.json', import.meta.url), 'utf8'));
const apply = process.argv.includes('--apply');
if (!Array.isArray(rows) || rows.length !== 2) throw new Error('Unexpected legacy listing snapshot count');
if (!process.env.DATABASE_URL) throw new Error('DATABASE_URL is missing');
const prisma = new PrismaClient({ adapter: new PrismaPg({ connectionString: process.env.DATABASE_URL }) });
try {
  const owners = await prisma.user.findMany({ where: { role: 'OWNER', status: 'ACTIVE' },
    select: { id: true, email: true } });
  if (owners.length !== 1) throw new Error('Expected exactly one active OWNER');
  const email = process.env.LEGACY_SELLER_EMAIL?.trim().toLowerCase();
  if (!email || owners[0].email.toLowerCase() !== email) {
    throw new Error('Set LEGACY_SELLER_EMAIL to the verified existing OWNER email locally');
  }
  const ids = new Set();
  for (const row of rows) {
    if (!/^[0-9a-f-]{36}$/i.test(row.id) || ids.has(row.id)) throw new Error('Duplicate/invalid listing ID');
    ids.add(row.id);
    if (row.status !== 'pending' || !['new','used'].includes(row.item_condition)) {
      throw new Error('Unexpected listing state: ' + row.id);
    }
    if (typeof row.title !== 'string' || row.title.length < 5 ||
        typeof row.description !== 'string' || row.description.length < 10 ||
        !(Number(row.price_ils) > 0) ||
        !Number.isSafeInteger(row.quantity_available) || row.quantity_available < 1) {
      throw new Error('Invalid listing data: ' + row.id);
    }
  }
  const existing = await prisma.marketplaceListing.findMany({ where: { id: { in: rows.map(r => r.id) } },
    select: { id: true, sellerId: true } });
  if (existing.some(r => r.sellerId !== owners[0].id)) {
    throw new Error('Listing UUID conflict with a different seller; refusing import');
  }
  console.log(JSON.stringify({ mode: apply ? 'APPLY' : 'DRY_RUN', legacyListings: rows.length,
    alreadyPresent: existing.length, toInsert: rows.length - existing.length, assignedRole: 'OWNER' }, null, 2));
  if (!apply) { console.log('No changes made.'); process.exit(0); }
  await prisma.$transaction(async tx => {
    for (const row of rows) {
      const found = await tx.marketplaceListing.findUnique({ where: { id: row.id } });
      if (found) {
        if (found.sellerId !== owners[0].id) throw new Error('Listing ownership conflict');
        continue;
      }
      await tx.marketplaceListing.create({ data: {
        id: row.id, sellerId: owners[0].id,
        title: row.title, description: row.description, priceIls: String(row.price_ils),
        quantityAvailable: row.quantity_available, itemCondition: row.item_condition,
        status: 'PENDING', createdAt: new Date(row.created_at),
      } });
    }
  });
  const after = await prisma.marketplaceListing.count({ where: { id: { in: rows.map(r => r.id) },
    sellerId: owners[0].id } });
  if (after !== rows.length) throw new Error('Post-import verification failed');
  console.log('Legacy listings verified in PostgreSQL: ' + after + '. Supabase untouched.');
} finally { await prisma.$disconnect(); }
