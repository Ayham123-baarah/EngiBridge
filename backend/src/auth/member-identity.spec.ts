import { describe, expect, it } from 'vitest';
import { memberSearch, normalizeUsername, presentMember } from './member-identity.js';

describe('EngiBridge usernames', () => {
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
