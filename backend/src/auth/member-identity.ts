import { BadRequestException } from '@nestjs/common';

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
