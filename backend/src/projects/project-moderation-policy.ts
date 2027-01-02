import type { Prisma } from '../generated/prisma/client.js';

export const publicProjectWhere = {
  status: 'APPROVED', archivedAt: null, publishedAt: { not: null },
  owner: { status: 'ACTIVE', emailVerifiedAt: { not: null } },
} satisfies Prisma.ProjectWhereInput;

// Existing report-hidden projects retain this marker without a schema migration.
export const reportHiddenProjectReason = 'Unpublished after a content report review.';
