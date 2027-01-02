import type { Prisma } from '../generated/prisma/client.js';

export const publicListingWhere = {
  status: 'APPROVED', availability: 'AVAILABLE', quantityAvailable: { gt: 0 },
  seller: { status: 'ACTIVE', emailVerifiedAt: { not: null } },
} satisfies Prisma.MarketplaceListingWhereInput;

// Preserve compatibility with listings hidden before the restore feature.
export const reportHiddenListingReason = 'Unpublished after a content report review.';
