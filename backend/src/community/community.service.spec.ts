import { describe, expect, it, vi } from 'vitest';
import type { PrismaService } from '../prisma/prisma.service.js';
import { CommunityService, communityBody, communityTags, visiblePost, visibleMember } from './community.service.js';

describe('CommunityService', () => {
  it('normalizes hashtags and validates content', () => {
    expect(communityTags('#FPGA #fpga #Arduino #هندسة')).toEqual(['fpga','arduino','هندسة']);
    expect(communityBody('  hello  ', 20)).toBe('hello');
    expect(() => communityBody('  ', 20)).toThrow();
  });
  it('uses the authenticated author when creating a post', async () => {
    const create = vi.fn().mockResolvedValue({ id: 'p' });
    const tx = { communityPost: { create, count: vi.fn().mockResolvedValue(0) }, $queryRaw: vi.fn() };
    const s = new CommunityService({ $transaction: (fn: (value: typeof tx) => unknown) => fn(tx) } as unknown as PrismaService);
    await s.create('u', { type: 'QUESTION', body: ' #FPGA ' });
    expect(create).toHaveBeenCalledWith({ data: { authorId: 'u', type: 'QUESTION', body: '#FPGA', tags: ['fpga'] }, select: { id: true } });
  });
  it('scopes edit and deletion to the owner', async () => {
    const updateMany = vi.fn().mockResolvedValue({ count: 0 });
    const deleteMany = vi.fn().mockResolvedValue({ count: 0 });
    const s = new CommunityService({ communityPost: { updateMany, deleteMany } } as unknown as PrismaService);
    await expect(s.edit('other', 'p', { type: 'GENERAL', body: 'text' })).rejects.toThrow('Post not found');
    await expect(s.remove('other', 'p')).rejects.toThrow('Post not found');
    expect(updateMany).toHaveBeenCalledWith(expect.objectContaining({ where: { id: 'p', authorId: 'other', repostOfId: null, hiddenAt: null } }));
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
    const tx = { communityPost: { upsert, count: vi.fn().mockResolvedValue(0) }, $queryRaw: vi.fn() };
    const s = new CommunityService({communityPost:{findFirst}, $transaction: (fn: (value: typeof tx) => unknown) => fn(tx)} as unknown as PrismaService);
    await s.repost('a','r');
    expect(upsert).toHaveBeenCalledWith(expect.objectContaining({where:{authorId_repostOfId:{authorId:'a',repostOfId:'p'}}}));
  });

  it('denies report administration to ordinary users', async () => {
    const s = new CommunityService({} as PrismaService);
    await expect(s.reports('USER')).rejects.toThrow('Moderator required');
    await expect(s.resolve('u','USER','r',{action:'HIDE'})).rejects.toThrow('Moderator required');
  });
  it('limits post creation before writing', async () => {
    const create = vi.fn();
    const tx = { communityPost: { create, count: vi.fn().mockResolvedValue(5) }, $queryRaw: vi.fn() };
    const s = new CommunityService({$transaction: (fn: (value: typeof tx) => unknown) => fn(tx)} as unknown as PrismaService);
    await expect(s.create('u',{type:'GENERAL',body:'test'})).rejects.toThrow('Too many submissions');
    expect(create).not.toHaveBeenCalled();
  });

  it('filters hidden posts and both directions of community blocks', () => {
    expect(visibleMember('u')).toMatchObject({
      communityBlocks: { none: { blockedId: 'u' } },
      communityBlockedBy: { none: { blockerId: 'u' } },
    });
    expect(visiblePost('u')).toMatchObject({ hiddenAt: null, author: visibleMember('u'),
      OR: [{repostOfId:null},{repostOf:{hiddenAt:null,author:visibleMember('u')}}] });
  });
  it('rejects self-report and does not create a report for invisible content', async () => {
    const findFirst = vi.fn().mockResolvedValueOnce({authorId:'u'}).mockResolvedValueOnce(null);
    const upsert = vi.fn();
    const s = new CommunityService({communityPost:{findFirst},communityReport:{upsert}} as unknown as PrismaService);
    await expect(s.report('u','POST','p',{reason:'SPAM'})).rejects.toThrow('Cannot report your own content');
    await expect(s.report('u','POST','p',{reason:'SPAM'})).rejects.toThrow('Content not found');
    expect(upsert).not.toHaveBeenCalled();
  });

  it('scopes community activity to visible content, excludes saves and marks only the viewer as read', async () => {
    const findMany = vi.fn().mockResolvedValue([]);
    const updateMany = vi.fn().mockResolvedValue({count:1});
    const s = new CommunityService({
      user:{findUnique:vi.fn().mockResolvedValue({username:'viewer',communityActivitySeenAt:null}),updateMany},
      communityReaction:{findMany},communityComment:{findMany},communityFollow:{findMany},communityPost:{findMany},
    } as unknown as PrismaService);
    const result = await s.activity('viewer-id');
    expect(result.items).toEqual([]);
    expect(result.unread).toBe(0);
    expect(findMany).toHaveBeenCalledWith(expect.objectContaining({where:expect.objectContaining({
      type:{not:'SAVE'},user:visibleMember('viewer-id'),post:{...visiblePost('viewer-id'),authorId:'viewer-id'},
    })}));
    await s.markActivityRead('viewer-id',result.snapshot);
    expect(updateMany).toHaveBeenCalledWith(expect.objectContaining({where:expect.objectContaining({id:'viewer-id'})}));
  });

  it('groups reactions by actor and post and distinguishes replies', async () => {
    const now = new Date(Date.now()-1000);
    const author = {id:'other',name:'Other',username:'other',major:'Engineering',photos:[]};
    const react = (postId:string,type:string) => ({postId,userId:author.id,type,createdAt:now,user:author});
    const s = new CommunityService({
      user:{findUnique:vi.fn().mockResolvedValue({username:'viewer',communityActivitySeenAt:null})},
      communityReaction:{findMany:vi.fn().mockResolvedValue([react('p','LIKE'),react('p','HELPFUL'),react('q','INSPIRING')])},
      communityComment:{findMany:vi.fn().mockResolvedValue([{id:'c',postId:'p',body:'thanks',createdAt:now,author,
        post:{authorId:'viewer'},parent:{authorId:'viewer',hiddenAt:null}}])},
      communityFollow:{findMany:vi.fn().mockResolvedValue([])},communityPost:{findMany:vi.fn().mockResolvedValue([])},
    } as unknown as PrismaService);
    const result = await s.activity('viewer');
    expect(result.unread).toBe(3);
    expect(result.items).toEqual(expect.arrayContaining([
      expect.objectContaining({id:'reaction:p:other',reactionTypes:['LIKE','HELPFUL']}),
      expect.objectContaining({id:'reaction:q:other',reactionTypes:['INSPIRING']}),
      expect.objectContaining({id:'comment:c',kind:'REPLY'}),
    ]));
  });
});
