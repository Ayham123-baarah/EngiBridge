// One-time, local-only owner bootstrap. Never expose this operation as HTTP.
import 'dotenv/config';
import { PrismaClient } from '../dist/src/generated/prisma/client.js';
import { PrismaPg } from '@prisma/adapter-pg';

const email = process.env.OWNER_EMAIL?.trim().toLowerCase();
if (!email || !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) {
  throw new Error('Set OWNER_EMAIL to the exact existing account email');
}
if (!process.env.DATABASE_URL) {
  throw new Error('DATABASE_URL is required');
}

const prisma = new PrismaClient({
  adapter: new PrismaPg({ connectionString: process.env.DATABASE_URL }),
});
try {
  await prisma.$transaction(async tx => {
    const ownerCount = await tx.user.count({ where: { role: 'OWNER' } });
    if (ownerCount > 0) {
      throw new Error('An OWNER already exists. Use the OWNER admin dashboard');
    }
    const user = await tx.user.findUnique({ where: { email }, select: { id: true } });
    if (!user) throw new Error('The account must be registered first');
    await tx.user.update({
      where: { id: user.id },
      data: { role: 'OWNER', status: 'ACTIVE' },
    });
    console.log('Owner bootstrap completed for the selected existing user');
  });
} finally {
  await prisma.$disconnect();
}
