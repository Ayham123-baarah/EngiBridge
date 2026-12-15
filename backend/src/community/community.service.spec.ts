import { describe, expect, it, vi } from 'vitest';
import type { PrismaService } from '../prisma/prisma.service.js';
import { CommunityService, communityBody, communityTags, visiblePost, visibleMember } from './community.service.js';

describe('CommunityService', () => {
  it('separates project and community reports on the server, including resolved history', async () => {
    const findMany = vi.fn().mockResolvedValue([]);
    const count = vi.fn().mockResolvedValueOnce(3).mockResolvedValueOnce(7).mockResolvedValueOnce(2)
      .mockResolvedValueOnce(3).mockResolvedValueOnce(7).mockResolvedValueOnce(2);
    const empty = {findMany:vi.fn().mockResolvedValue([])};
    const service = new CommunityService({
      communityReport:{findMany,count},communityPost:empty,communityComment:empty,
      project:empty,projectComment:empty,
    } as unknown as PrismaService);
    const result = await service.reports('ADMIN',{scope:'projects',status:'pending',page:2});
    expect(findMany).toHaveBeenLastCalledWith(expect.objectContaining({
      where:{resolvedAt:null,targetKind:{in:['PROJECT','PROJ_COMMENT']}},skip:20,take:21,
    }));
    expect(result.pendingCounts).toEqual({community:3,projects:7,marketplace:2});
    expect(result.hasMore).toBe(false);
    await service.reports('OWNER',{scope:'community',status:'resolved'});
    expect(findMany).toHaveBeenLastCalledWith(expect.objectContaining({
      where:{resolvedAt:{not:null},targetKind:{in:['POST','COMMENT']}},skip:0,take:21,
    }));
    await expect(service.reports('USER',{scope:'projects',status:'resolved'})).rejects.toThrow('Moderator required');
    expect(findMany).toHaveBeenCalledTimes(2);
  });

  it('reports only visible listings belonging to another member and separates their queue',async()=>{
    const findFirst=vi.fn().mockResolvedValue({sellerId:'seller'});
    const upsert=vi.fn().mockResolvedValue({id:'report'});
    const findMany=vi.fn().mockResolvedValue([{id:'report',targetKind:'LISTING',targetId:'listing',reporter:{name:'Buyer'}}]);
    const empty={findMany:vi.fn().mockResolvedValue([])};
    const service=new CommunityService({
      marketplaceListing:{findFirst,findMany:vi.fn().mockResolvedValue([{id:'listing',title:'Motor',description:'Working motor',priceIls:10,quantityAvailable:2,status:'APPROVED',availability:'AVAILABLE',seller:{name:'Seller'}}])},
      communityReport:{upsert,findMany,count:vi.fn().mockResolvedValue(1)},
      communityPost:empty,communityComment:empty,project:empty,projectComment:empty,
    } as unknown as PrismaService);
    await service.report('buyer','LISTING','listing',{reason:'FRAUD'});
    expect(findFirst).toHaveBeenCalledWith(expect.objectContaining({where:expect.objectContaining({
      id:'listing',status:'APPROVED',availability:'AVAILABLE',seller:visibleMember('buyer'),
    })}));
    expect(upsert).toHaveBeenCalledWith(expect.objectContaining({create:expect.objectContaining({
      reporterId:'buyer',targetKind:'LISTING',targetId:'listing',
    })}));
    await expect(service.report('seller','LISTING','listing',{reason:'FRAUD'})).rejects.toThrow('Cannot report your own content');
    findFirst.mockResolvedValueOnce(null);
    await expect(service.report('buyer','LISTING','hidden',{reason:'FRAUD'})).rejects.toThrow('Content not found');
    expect(upsert).toHaveBeenCalledTimes(1);
    const result=await service.reports('ADMIN',{scope:'marketplace'});
    expect(findMany).toHaveBeenCalledWith(expect.objectContaining({where:{resolvedAt:null,targetKind:{in:['LISTING']}}}));
    expect(result.items[0].target).toEqual(expect.objectContaining({author:{name:'Seller'},hiddenAt:null,body:expect.stringContaining('Motor')}));
  });

  it('unpublishes reported listings and records moderation in one transaction',async()=>{
    const updateMany=vi.fn().mockResolvedValue({count:1});
    const claim=vi.fn().mockResolvedValue({count:1});
    const audit=vi.fn().mockResolvedValue({});
    const tx={communityReport:{findFirst:vi.fn().mockResolvedValue({id:'r',targetKind:'LISTING',targetId:'l'}),updateMany:claim},
      marketplaceListing:{updateMany},adminAuditEvent:{create:audit}};
    const service=new CommunityService({$transaction:(fn:(value:typeof tx)=>unknown)=>fn(tx)} as unknown as PrismaService);
    await expect(service.resolve('admin','ADMIN','r',{action:'HIDE'})).resolves.toEqual({resolved:true});
    expect(updateMany).toHaveBeenCalledWith({where:{id:'l',status:'APPROVED',availability:'AVAILABLE'},
      data:{status:'REJECTED',rejectionReason:'Unpublished after a content report review.',revision:{increment:1}}});
    expect(audit).toHaveBeenCalledWith({data:expect.objectContaining({action:'listing.report.hidden',targetId:'l',actorId:'admin'})});
    await expect(service.resolve('buyer','USER','r',{action:'HIDE'})).rejects.toThrow('Moderator required');
    expect(updateMany).toHaveBeenCalledTimes(1);
  });

  it('restores only report-hidden listings as owner and preserves report history',async()=>{
    const updateMany=vi.fn().mockResolvedValue({count:1});
    const report=vi.fn().mockResolvedValue({targetId:'listing'});
    const latest=vi.fn().mockResolvedValue({action:'listing.report.hidden'});
    const audit=vi.fn().mockResolvedValue({});
    const tx={communityReport:{findFirst:report},marketplaceListing:{updateMany},
      adminAuditEvent:{findFirst:latest,create:audit}};
    const transaction=vi.fn((fn:(value:typeof tx)=>unknown)=>fn(tx));
    const service=new CommunityService({$transaction:transaction} as unknown as PrismaService);
    const dto={revision:4,reason:'  Report was mistaken  '};
    for (const role of ['ADMIN','USER']) {
      await expect(service.restoreReportedListing('user',role,'r',dto)).rejects.toThrow('Platform owner required');
    }
    await expect(service.restoreReportedListing('owner','OWNER','r',{...dto,reason:' '})).rejects.toThrow('Invalid content length');
    await expect(service.restoreReportedListing('owner','OWNER','r',{...dto,revision:-1})).rejects.toThrow('Invalid listing revision');
    expect(transaction).not.toHaveBeenCalled();
    await expect(service.restoreReportedListing('owner','OWNER','r',dto)).resolves.toEqual({restored:true,id:'listing',revision:5});
    expect(report).toHaveBeenCalledWith({where:{id:'r',targetKind:'LISTING',resolution:'HIDE',resolvedAt:{not:null}},select:{targetId:true}});
    expect(updateMany).toHaveBeenCalledWith({
      where:{id:'listing',revision:4,status:'REJECTED',availability:'AVAILABLE',
        rejectionReason:'Unpublished after a content report review.',quantityAvailable:{gt:0},seller:{status:'ACTIVE',emailVerifiedAt:{not:null}}},
      data:{status:'APPROVED',rejectionReason:null,revision:{increment:1}},
    });
    expect(audit).toHaveBeenCalledWith({data:{actorId:'owner',actorRole:'OWNER',action:'listing.report.restored',
      targetId:'listing',detail:'Report r · Report was mistaken'}});
    report.mockResolvedValueOnce(null);
    await expect(service.restoreReportedListing('owner','OWNER','r',dto)).rejects.toThrow('Hidden listing report not found');
    latest.mockResolvedValueOnce({action:'listing.rejected'});
    await expect(service.restoreReportedListing('owner','OWNER','r',dto)).rejects.toThrow('not most recently hidden');
    updateMany.mockResolvedValueOnce({count:0});
    await expect(service.restoreReportedListing('owner','OWNER','r',dto)).rejects.toThrow('no longer eligible');
    expect(updateMany).toHaveBeenCalledTimes(2);
    expect(audit).toHaveBeenCalledTimes(1);
  });

  it('offers restoration only to the owner for eligible hidden listings',async()=>{
    const empty={findMany:vi.fn().mockResolvedValue([])};
    const seller={name:'Seller',status:'ACTIVE',emailVerifiedAt:new Date()};
    const listing={id:'listing',title:'Motor',description:'Motor listing',priceIls:10,quantityAvailable:3,
      status:'REJECTED',availability:'AVAILABLE',rejectionReason:'Unpublished after a content report review.',revision:4,seller};
    const findMany=vi.fn().mockResolvedValue([listing]);
    const service=new CommunityService({
      communityReport:{findMany:vi.fn().mockResolvedValue([{id:'r',targetKind:'LISTING',targetId:'listing',resolution:'HIDE',reporter:{name:'Buyer'}}]),count:vi.fn().mockResolvedValue(0)},
      marketplaceListing:{findMany},communityPost:empty,communityComment:empty,project:empty,projectComment:empty,
    } as unknown as PrismaService);
    const query={scope:'marketplace',status:'resolved'} as const;
    expect((await service.reports('OWNER',query)).items[0].target).toMatchObject({canRestore:true,revision:4,author:{name:'Seller'}});
    expect((await service.reports('ADMIN',query)).items[0].target).toMatchObject({canRestore:false});
    for (const change of [{rejectionReason:'Ordinary review rejection'},{availability:'ARCHIVED'},
      {quantityAvailable:0},{seller:{...seller,status:'SUSPENDED'}},{status:'APPROVED'}]) {
      findMany.mockResolvedValueOnce([{...listing,...change}]);
      expect((await service.reports('OWNER',query)).items[0].target).toMatchObject({canRestore:false});
    }
  });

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

  it('keeps liked and saved collections scoped to the authenticated user', async () => {
    const findMany = vi.fn().mockResolvedValue([]);
    const s = new CommunityService({communityPost:{findMany}} as unknown as PrismaService);
    for (const [scope,type] of [['liked','LIKE'],['saved','SAVE']] as const) {
      await s.feed('viewer',{scope,authorId:'another-member'});
      expect(findMany).toHaveBeenLastCalledWith(expect.objectContaining({
        where:expect.objectContaining({AND:[visiblePost('viewer')],authorId:'another-member',
          reactions:{some:{userId:'viewer',type}}}),
      }));
    }
  });

  it('lists only visible post likers, excludes saves and checks post access', async () => {
    const findFirst = vi.fn().mockResolvedValueOnce({id:'p'}).mockResolvedValueOnce(null);
    const user = {id:'liker',name:'Liker',username:'liker',major:'Engineering',photos:[]};
    const findMany = vi.fn().mockResolvedValue(Array.from({length:21},()=>({user})));
    const s = new CommunityService({communityPost:{findFirst},communityReaction:{findMany}} as unknown as PrismaService);
    const result = await s.likes('viewer','p',2);
    expect(findFirst).toHaveBeenCalledWith({where:{id:'p',...visiblePost('viewer')},select:{id:true}});
    expect(findMany).toHaveBeenCalledWith(expect.objectContaining({
      where:{postId:'p',type:'LIKE',user:visibleMember('viewer')},skip:20,take:21,
    }));
    expect(result.items).toHaveLength(20);
    expect(result.items[0]).toEqual({id:'liker',name:'Liker',username:'liker',major:'Engineering',avatarUrl:null});
    expect(result.hasMore).toBe(true);
    await expect(s.likes('viewer','hidden')).rejects.toThrow('Post not found');
    expect(findMany).toHaveBeenCalledTimes(1);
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

  it('disables reposts and legacy reaction writes', async () => {
    const s = new CommunityService({communityPost:{findFirst:vi.fn().mockResolvedValue({id:'p'})}} as unknown as PrismaService);
    await expect(s.repost('a','p')).rejects.toThrow('Reposting is disabled');
    await expect(s.react('a','p',{type:'HELPFUL',active:true})).rejects.toThrow('Reaction no longer supported');
  });
  it('scopes comment likes to visible comments and the authenticated actor', async () => {
    const findFirst = vi.fn().mockResolvedValueOnce({id:'c'}).mockResolvedValueOnce(null);
    const upsert = vi.fn();
    const s = new CommunityService({communityComment:{findFirst},communityCommentLike:{upsert}} as unknown as PrismaService);
    await s.likeComment('u','c',true);
    expect(upsert).toHaveBeenCalledWith({where:{commentId_userId:{commentId:'c',userId:'u'}},create:{commentId:'c',userId:'u'},update:{}});
    await expect(s.likeComment('u','c',true)).rejects.toThrow('Comment not found');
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
      repostOfId:null });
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
      type:'LIKE',user:visibleMember('viewer-id'),post:{...visiblePost('viewer-id'),authorId:'viewer-id'},
    })}));
    await s.markActivityRead('viewer-id',result.snapshot);
    expect(updateMany).toHaveBeenCalledWith(expect.objectContaining({where:expect.objectContaining({id:'viewer-id'})}));
  });

  it('returns only like activity and distinguishes replies', async () => {
    const now = new Date(Date.now()-1000);
    const author = {id:'other',name:'Other',username:'other',major:'Engineering',photos:[]};
    const react = (postId:string) => ({postId,userId:author.id,type:'LIKE',createdAt:now,user:author,post:{body:'  Engineering\n update  '}});
    const findMany = vi.fn().mockResolvedValue([react('p'),react('q')]);
    const s = new CommunityService({
      user:{findUnique:vi.fn().mockResolvedValue({username:'viewer',communityActivitySeenAt:null})},
      communityReaction:{findMany},
      communityComment:{findMany:vi.fn().mockResolvedValue([{id:'c',postId:'p',body:'thanks',createdAt:now,author,
        post:{authorId:'viewer',body:'Original post'},parent:{authorId:'viewer',hiddenAt:null}}])},
      communityFollow:{findMany:vi.fn().mockResolvedValue([])},communityPost:{findMany:vi.fn().mockResolvedValue([])},
    } as unknown as PrismaService);
    const result = await s.activity('viewer');
    expect(findMany).toHaveBeenCalledWith(expect.objectContaining({where:expect.objectContaining({type:'LIKE'})}));
    expect(result.unread).toBe(3);
    expect(result.items).toEqual(expect.arrayContaining([
      expect.objectContaining({id:'reaction:p:other',reactionTypes:['LIKE'],preview:'Engineering update'}),
      expect.objectContaining({id:'reaction:q:other',reactionTypes:['LIKE']}),
      expect.objectContaining({id:'comment:c',kind:'REPLY',commentId:'c',preview:'thanks'}),
    ]));
  });
});
