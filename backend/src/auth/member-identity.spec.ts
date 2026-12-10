import { describe, expect, it, vi } from 'vitest';
import { memberSearch, normalizeUsername, presentMember, searchMembers, usernameCandidate } from './member-identity.js';

import type { PrismaService } from '../prisma/prisma.service.js';

describe('EngiBridge usernames', () => {
  it('generates readable handles and numbered alternatives', () => {
    expect(usernameCandidate('Ayham Baarah')).toBe('ayham.baarah');
    expect(usernameCandidate('Ayham Baarah', 1)).toBe('ayham.baarah2');
    expect(usernameCandidate('أيهم بعارة')).toBe('member');
    expect(normalizeUsername(usernameCandidate('A'.repeat(80), 99))).toHaveLength(27);
  });

  it('places exact handles ahead of partial matches, excluding previous results', async () => {
    const row = (id: string, username: string) => ({
      id, username, name: username, status: 'ACTIVE', photos: [],
    });
    const findMany = vi.fn()
      .mockResolvedValueOnce([row('exact', 'student')])
      .mockResolvedValueOnce([])
      .mockResolvedValueOnce([row('prefix', 'student2')])
      .mockResolvedValueOnce([row('partial', 'other')]);
    const prisma = { user: { findMany } } as unknown as PrismaService;
    const items = await searchMembers(prisma, 'viewer', 'student');
    expect(items.map(item => item.id)).toEqual(['exact', 'prefix', 'partial']);
    expect(findMany.mock.calls[3][0].where.id.notIn).toEqual(['viewer', 'exact', 'prefix']);
    expect(findMany.mock.calls[3][0].take).toBe(18);
  });

  it('normalizes the case and validates handles', () => {
    expect(normalizeUsername(' Ayham.Baarah ')).toBe('ayham.baarah');
    for (const value of ['ab', 'a b', '@name', 'a/b', 'a'.repeat(41)]) {
      expect(() => normalizeUsername(value)).toThrow();
    }
  });
  it('searches handles without treating underscores as wildcards', () => {
    expect(memberSearch('@student_1')).toEqual({ username: {
      startsWith: 'student\\_1', mode: 'insensitive',
    } });
    expect(memberSearch('Ayham')).toHaveProperty('OR');
  });
  it('presents only the public identity and a versioned avatar', () => {
    expect(presentMember({ id: 'id', name: 'Student', username: 'student',
      status: 'ACTIVE', photos: [{ version: 'version' }] })).toEqual({
      id: 'id', name: 'Student', username: 'student', avatarUrl: '/profiles/id/photos/avatar/version',
    });
  });
});
