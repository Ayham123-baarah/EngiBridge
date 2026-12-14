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
    expect(updateMany).toHaveBeenCalledWith(expect.objectContaining({ where: { id: 'p', authorId: 'other', repostOfId: null } }));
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

  it('rejects self-follow and uses the authenticated follower', async () => {
    const upsert = vi.fn().mockResolvedValue({});
    const s = new CommunityService({ user: { findFirst: vi.fn().mockResolvedValue({ id: 'b' }) },
      communityFollow: { upsert } } as unknown as PrismaService);
    await expect(s.follow('a','a',{ active:true })).rejects.toThrow('Cannot follow yourself');
    await s.follow('a','b',{ active:true });
    expect(upsert).toHaveBeenCalledWith({ where: { followerId_followedId: { followerId:'a', followedId:'b' } }, create: { followerId:'a', followedId:'b' }, update:{} });
  });
  it('rejects replies to comments outside the current post', async () => {
    const create = vi.fn();
    const s = new CommunityService({ communityPost: { findFirst: vi.fn().mockResolvedValue({ id:'p' }) },
      communityComment: { findFirst: vi.fn().mockResolvedValue(null), create } } as unknown as PrismaService);
    await expect(s.comment('a','p',{ body:'reply', parentId:'other' })).rejects.toThrow('Comment not found');
    expect(create).not.toHaveBeenCalled();
  });
  it('restricts best answers to the question owner', async () => {
    const updateMany = vi.fn();
    const s = new CommunityService({ communityPost: { findFirst: vi.fn().mockResolvedValue(null), updateMany } } as unknown as PrismaService);
    await expect(s.answer('a','p',{ commentId:'c', active:true })).rejects.toThrow('Question not found');
    expect(updateMany).not.toHaveBeenCalled();
  });

  it('does not duplicate reposts and points to the original', async () => {
    const findFirst = vi.fn().mockResolvedValueOnce({id:'r',authorId:'b',repostOfId:'p'}).mockResolvedValueOnce(null);
    const upsert = vi.fn().mockResolvedValue({id:'new'});
    const s = new CommunityService({communityPost:{findFirst,upsert}} as unknown as PrismaService);
    await s.repost('a','r');
    expect(upsert).toHaveBeenCalledWith(expect.objectContaining({where:{authorId_repostOfId:{authorId:'a',repostOfId:'p'}}}));
  });
});
