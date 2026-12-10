import { BadRequestException } from '@nestjs/common';
import type { Prisma } from '../generated/prisma/client.js';
import type { PrismaService } from '../prisma/prisma.service.js';

export function normalizeUsername(value: string): string {
  const username = value.trim().toLowerCase();
  if (!/^[a-z0-9][a-z0-9._]{2,39}$/.test(username)) {
    throw new BadRequestException('Username must be 3–40 characters: letters, numbers, dots or underscores.');
  }
  return username;
}

export const memberPhotoSelect = {
  id: true, name: true, username: true, status: true,
  photos: { where: { kind: 'AVATAR' as const }, select: { version: true }, take: 1 },
} as const;

export function presentMember(row: { id: string; name: string; username: string;
  status: string; photos: { version: string }[] }) {
  const version = row.photos[0]?.version;
  return { id: row.id, name: row.name, username: row.username,
    avatarUrl: row.status === 'ACTIVE' && version
      ? '/profiles/' + row.id + '/photos/avatar/' + version : null };
}

export function memberSearch(raw: string) {
  const query = raw.trim();
  if (!query || query.length > 80) throw new BadRequestException('Enter 1–80 characters');
  const literal = (value: string) => value.replace(/[\\%_]/g, '\\$&');
  if (query.startsWith('@')) {
    const handle = query.slice(1);
    if (!handle) throw new BadRequestException('Enter a username after @');
    return { username: { startsWith: literal(handle), mode: 'insensitive' as const } };
  }
  return { OR: [
    { name: { contains: literal(query), mode: 'insensitive' as const } },
    { username: { startsWith: literal(query), mode: 'insensitive' as const } },
  ] };
}

/** Generate a readable candidate without changing an existing user's handle. */
export function usernameCandidate(name: string, attempt = 0): string {
  const base = name.normalize('NFKD').replace(/[\u0300-\u036f]/g, '')
    .toLowerCase().replace(/[^a-z0-9]+/g, '.').replace(/^\.+|\.+$/g, '')
    .slice(0, 24).replace(/\.+$/g, '');
  const stem = base.length >= 3 ? base : 'member';
  return stem + (attempt === 0 ? '' : String(attempt + 1));
}

/** Query each relevance tier before applying the overall result limit. */
export async function searchMembers(prisma: PrismaService, actorId: string, raw: string) {
  const fallback = memberSearch(raw);
  const query = raw.trim();
  const handleOnly = query.startsWith('@');
  const value = handleOnly ? query.slice(1) : query;
  const literal = value.replace(/[\\%_]/g, '\\$&');
  const exactUsername = { username: { equals: value, mode: 'insensitive' as const } };
  const prefixUsername = { username: { startsWith: literal, mode: 'insensitive' as const } };
  const tiers: Prisma.UserWhereInput[] = handleOnly
    ? [exactUsername, fallback]
    : [
        exactUsername,
        { name: { equals: value, mode: 'insensitive' } },
        { OR: [prefixUsername, { name: { startsWith: literal, mode: 'insensitive' } }] },
        fallback,
      ];
  const rows: Prisma.UserGetPayload<{ select: typeof memberPhotoSelect }>[] = [];
  const excluded = [actorId];
  for (const tier of tiers) {
    if (rows.length >= 20) break;
    const matches = await prisma.user.findMany({
      where: { id: { notIn: excluded }, status: 'ACTIVE',
        emailVerifiedAt: { not: null }, ...tier },
      select: memberPhotoSelect,
      orderBy: [{ username: 'asc' }, { id: 'asc' }],
      take: 20 - rows.length,
    });
    for (const match of matches) {
      if (excluded.includes(match.id)) continue;
      rows.push(match);
      excluded.push(match.id);
    }
  }
  return rows.map(presentMember);
}
