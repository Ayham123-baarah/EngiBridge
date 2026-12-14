import { describe, expect, it, vi } from 'vitest';
import type { PrismaService } from '../prisma/prisma.service.js';
import { CommunityService, communityBody, communityTags } from './community.service.js';

describe('CommunityService', () => {
  it('normalizes hashtags and validates content', () => {
    expect(communityTags('#FPGA #fpga #Arduino #هندسة')).toEqual(['fpga','arduino','هندسة']);
    expect(communityBody('  hello  ', 20)).toBe('hello');
    expect(() => communityBody('  ', 20)).toThrow();
  });
  it('uses the authenticated author when creating a post', async () => {
    const create = vi.fn().mockResolvedValue({ id: 'p' });
    const s = new CommunityService({ communityPost: { create } } as unknown as PrismaService);
    await s.create('u', { type: 'QUESTION', body: ' #FPGA ' });
    expect(create).toHaveBeenCalledWith({ data: { authorId: 'u', type: 'QUESTION', body: '#FPGA', tags: ['fpga'] }, select: { id: true } });
  });
  it('scopes edit and deletion to the owner', async () => {
    const updateMany = vi.fn().mockResolvedValue({ count: 0 });
    const deleteMany = vi.fn().mockResolvedValue({ count: 0 });
    const s = new CommunityService({ communityPost: { updateMany, deleteMany } } as unknown as PrismaService);
    await expect(s.edit('other', 'p', { type: 'GENERAL', body: 'text' })).rejects.toThrow('Post not found');
    await expect(s.remove('other', 'p')).rejects.toThrow('Post not found');
    expect(updateMany).toHaveBeenCalledWith(expect.objectContaining({ where: { id: 'p', authorId: 'other' } }));
    expect(deleteMany).toHaveBeenCalledWith({ where: { id: 'p', authorId: 'other' } });
  });
  it('uses idempotent user-scoped reactions and rejects invisible posts', async () => {
    const findFirst = vi.fn().mockResolvedValue({ id: 'p' });
    const upsert = vi.fn().mockResolvedValue({});
    const s = new CommunityService({ communityPost: { findFirst }, communityReaction: { upsert } } as unknown as PrismaService);
    await s.react('u','p',{ type:'SAVE', active:true });
    expect(upsert).toHaveBeenCalledWith({ where: { postId_userId_type: { postId:'p', userId:'u', type:'SAVE' } }, create: { postId:'p', userId:'u', type:'SAVE' }, update:{} });
    findFirst.mockResolvedValue(null);
    await expect(s.react('u','p',{ type:'LIKE', active:true })).rejects.toThrow('Post not found');
  });
});
