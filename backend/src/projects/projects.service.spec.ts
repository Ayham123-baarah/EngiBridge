import { describe, expect, it, vi } from 'vitest';
import { Prisma, ProjectStatus, ProjectType } from '../generated/prisma/client.js';
import type { PrismaService } from '../prisma/prisma.service.js';
import { ProjectsService } from './projects.service.js';

const ownerId = 'ada0e5be-a10e-4a51-9dc9-f6c1ce12a861';
const id = 'b5e8ef02-5fc7-4b9d-9808-833c9454cb81';
const body = {
  title: '  CNC prototype  ', type: ProjectType.GRADUATION, categoryId: 1,
  shortDescription: 'Dual head CNC', description: 'Hardware prototype',
  technologies: ['Arduino', ' Arduino ', 'Python'],
};
const owner = { id: ownerId, name: 'Owner', username: 'project.owner', status: 'ACTIVE', photos: [] };
const draft = { id, revision: 0, status: ProjectStatus.DRAFT, owner, members: [],
  shortDescription: 'Dual head CNC', description: 'Hardware prototype' };

function fixture() {
  const project = {
    findMany: vi.fn().mockResolvedValue([]), findFirst: vi.fn().mockResolvedValue(draft),
    groupBy: vi.fn().mockResolvedValue([]),
    create: vi.fn().mockResolvedValue(draft), updateMany: vi.fn().mockResolvedValue({ count: 1 }),
  };
  const category = { findFirst: vi.fn().mockResolvedValue({ id: 1 }), findMany: vi.fn().mockResolvedValue([]) };
  const projectReaction = {
    findMany: vi.fn().mockResolvedValue([{ projectId: id }]),
    upsert: vi.fn().mockResolvedValue({}), deleteMany: vi.fn().mockResolvedValue({ count: 1 }),
    count: vi.fn().mockResolvedValue(0),
  };
  const projectMember = { create: vi.fn().mockResolvedValue({}), findMany: vi.fn().mockResolvedValue([]),
    updateMany: vi.fn().mockResolvedValue({ count: 1 }), deleteMany: vi.fn().mockResolvedValue({ count: 1 }) };
  const user = { findFirst: vi.fn().mockResolvedValue({ id: 'other-user' }) };
  const projectComment = {findFirst:vi.fn().mockResolvedValue({id:'parent'}),
    findMany:vi.fn().mockResolvedValue([]),count:vi.fn().mockResolvedValue(0),
    create:vi.fn().mockResolvedValue({id:'comment'}),updateMany:vi.fn().mockResolvedValue({count:1})};
  const projectCommentLike = {upsert:vi.fn().mockResolvedValue({}),deleteMany:vi.fn().mockResolvedValue({count:1}),count:vi.fn().mockResolvedValue(0)};
  const communityReport = {upsert:vi.fn().mockResolvedValue({id:'report',resolvedAt:null})};
  const service = new ProjectsService({ project, projectCategory: category, projectReaction, projectMember, user,
    projectComment, projectCommentLike, communityReport } as unknown as PrismaService);
  return { service, project, category, projectReaction, projectMember, user, projectComment, projectCommentLike, communityReport };
}

describe('ProjectsService', () => {
  it('likes a visible comment idempotently and rejects comments from another project', async () => {
    const {service,projectComment,projectCommentLike} = fixture();
    const key = {commentId:'c',userId:ownerId};
    projectCommentLike.count.mockResolvedValueOnce(2).mockResolvedValueOnce(1);
    await expect(service.setCommentLiked(id,'c',ownerId,true)).resolves.toEqual({count:2,liked:true});
    expect(projectComment.findFirst).toHaveBeenCalledWith(expect.objectContaining({
      where:expect.objectContaining({id:'c',projectId:id,hiddenAt:null}),
    }));
    expect(projectCommentLike.upsert).toHaveBeenCalledWith({where:{commentId_userId:key},create:key,update:{}});
    await service.setCommentLiked(id,'c',ownerId,false);
    expect(projectCommentLike.deleteMany).toHaveBeenCalledWith({where:key});
    projectComment.findFirst.mockResolvedValueOnce(null);
    await expect(service.setCommentLiked(id,'foreign',ownerId,true)).rejects.toThrow('Comment not found');
    expect(projectCommentLike.upsert).toHaveBeenCalledTimes(1);
  });

  it('creates a trimmed comment and verifies that replies belong to a visible root in the same project', async () => {
    const {service,projectComment} = fixture();
    await service.comment(id,ownerId,{body:'  Useful design  ',parentId:'parent'});
    expect(projectComment.findFirst).toHaveBeenCalledWith(expect.objectContaining({
      where:expect.objectContaining({id:'parent',projectId:id,parentId:null,hiddenAt:null}),
    }));
    expect(projectComment.create).toHaveBeenCalledWith({
      data:{projectId:id,userId:ownerId,body:'Useful design',parentId:'parent'},select:{id:true},
    });
    projectComment.findFirst.mockResolvedValueOnce(null);
    await expect(service.comment(id,ownerId,{body:'reply',parentId:'foreign'})).rejects.toThrow('Comment not found');
    expect(projectComment.create).toHaveBeenCalledTimes(1);
  });

  it('rejects blank comments, non-public projects and excessive posting', async () => {
    const {service,project,projectComment} = fixture();
    await expect(service.comment(id,ownerId,{body:'   '})).rejects.toThrow('Invalid comment');
    projectComment.count.mockResolvedValueOnce(10);
    await expect(service.comment(id,ownerId,{body:'comment'})).rejects.toThrow('Too many comments');
    project.findFirst.mockResolvedValueOnce(null);
    await expect(service.comment(id,ownerId,{body:'comment'})).rejects.toThrow('Project not found');
    expect(projectComment.create).not.toHaveBeenCalled();
  });

  it('lists only visible threads and their reply counts with bounded pagination', async () => {
    const {service,projectComment} = fixture();
    projectComment.findMany.mockResolvedValueOnce([{id:'c',parentId:null,body:'hello',createdAt:new Date(),
      user:owner,likes:[{userId:ownerId}],_count:{replies:2,likes:3}}]);
    const result = await service.comments(id,ownerId,{page:2});
    expect(projectComment.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where:expect.objectContaining({projectId:id,parentId:null,hiddenAt:null}),skip:20,take:21,
    }));
    expect(result.items[0]).toMatchObject({id:'c',replyCount:2,likeCount:3,liked:true,author:{id:ownerId,name:'Owner'}});
  });

  it('allows only the comment author to soft-delete their own comment', async () => {
    const {service,projectComment} = fixture();
    await service.deleteComment(id,'comment',ownerId);
    expect(projectComment.updateMany).toHaveBeenCalledWith({
      where:{id:'comment',projectId:id,userId:ownerId,hiddenAt:null},data:{hiddenAt:expect.any(Date)},
    });
    projectComment.updateMany.mockResolvedValueOnce({count:0});
    await expect(service.deleteComment(id,'foreign',ownerId)).rejects.toThrow('Comment not found');
  });

  it('reports other members once per target and does not hide the project automatically', async () => {
    const {service,project,communityReport} = fixture();
    project.findFirst.mockResolvedValue({id,ownerId:'other'} as never);
    await service.report(id,ownerId,{reason:'SPAM',detail:'  misleading  '});
    const key={reporterId:ownerId,targetKind:'PROJECT',targetId:id};
    expect(communityReport.upsert).toHaveBeenCalledWith({
      where:{reporterId_targetKind_targetId:key},create:{...key,reason:'SPAM',detail:'misleading'},
      update:{},select:{id:true,resolvedAt:true},
    });
    expect(project.updateMany).not.toHaveBeenCalled();
    project.findFirst.mockResolvedValue({id,ownerId} as never);
    await expect(service.report(id,ownerId,{reason:'SPAM'})).rejects.toThrow('Cannot report your own content');
  });

  it('removes only accepted members of a project managed by its owner', async () => {
    const {service,project,projectMember} = fixture();
    await service.removeMember(id,'member',ownerId);
    expect(projectMember.updateMany).toHaveBeenCalledWith({
      where:{id:'member',projectId:id,status:'ACCEPTED',userId:{not:ownerId},project:{ownerId,archivedAt:null}},
      data:{status:'DECLINED',respondedAt:expect.any(Date),endedByOwner:true},
    });
    project.findFirst.mockResolvedValueOnce(null);
    await expect(service.removeMember(id,'member','stranger')).rejects.toThrow('Project not found');
    expect(projectMember.updateMany).toHaveBeenCalledTimes(1);
  });

  it('sets an authenticated project like idempotently without modifying saves', async () => {
    const { service, project, projectReaction } = fixture();
    projectReaction.count.mockResolvedValueOnce(3).mockResolvedValueOnce(1);
    await expect(service.setLiked(id, ownerId, true)).resolves.toEqual({count: 3, liked: true});
    expect(project.findFirst).toHaveBeenCalledWith({
      where: { id, status: 'APPROVED', archivedAt: null, publishedAt: { not: null },
        owner: { status: 'ACTIVE', emailVerifiedAt: { not: null },
          communityBlocks: { none: { blockedId: ownerId } }, communityBlockedBy: { none: { blockerId: ownerId } } } },
      select: { id: true },
    });
    const key = { projectId: id, userId: ownerId, type: 'LIKE' };
    expect(projectReaction.upsert).toHaveBeenCalledWith({
      where: { projectId_userId_type: key }, create: key, update: {},
    });
    projectReaction.count.mockResolvedValueOnce(2).mockResolvedValueOnce(0);
    await expect(service.setLiked(id, ownerId, false)).resolves.toEqual({count: 2, liked: false});
    expect(projectReaction.deleteMany).toHaveBeenCalledWith({where: key});
  });

  it('rejects likes and liker reads on unavailable or blocked projects', async () => {
    const { service, project, projectReaction } = fixture();
    project.findFirst.mockResolvedValue(null);
    await expect(service.setLiked(id, ownerId, true)).rejects.toThrow('Project not found');
    await expect(service.setLiked(id, ownerId, false)).rejects.toThrow('Project not found');
    await expect(service.likeState(id, ownerId)).rejects.toThrow('Project not found');
    await expect(service.likes(id, ownerId)).rejects.toThrow('Project not found');
    expect(projectReaction.upsert).not.toHaveBeenCalled();
    expect(projectReaction.deleteMany).not.toHaveBeenCalled();
    expect(projectReaction.count).not.toHaveBeenCalled();
    expect(projectReaction.findMany).not.toHaveBeenCalled();
  });

  it('counts and lists only visible verified likers, not saved reactions', async () => {
    const { service, projectReaction } = fixture();
    const user = {id: 'liker', name: 'Liker', username: 'liker', status: 'ACTIVE', photos: []};
    const visible = {status: 'ACTIVE', emailVerifiedAt: {not: null},
      communityBlocks: {none: {blockedId: ownerId}}, communityBlockedBy: {none: {blockerId: ownerId}}};
    const where = {projectId: id, type: 'LIKE', user: visible};
    projectReaction.count.mockResolvedValueOnce(21).mockResolvedValueOnce(0);
    await expect(service.likeState(id, ownerId)).resolves.toEqual({count: 21, liked: false});
    expect(projectReaction.count).toHaveBeenNthCalledWith(1, {where});
    expect(projectReaction.count).toHaveBeenNthCalledWith(2, {where: {...where, userId: ownerId}});
    projectReaction.findMany.mockResolvedValue(Array.from({length: 21}, () => ({user})));
    const result = await service.likes(id, ownerId, 2);
    expect(projectReaction.findMany).toHaveBeenCalledWith(expect.objectContaining({where, skip: 20, take: 21}));
    expect(result.hasMore).toBe(true);
    expect(result.items).toHaveLength(20);
    expect(result.items[0]).toEqual({id: 'liker', name: 'Liker', username: 'liker', avatarUrl: null});
  });

  it('invites a verified member only as the owner and never auto-accepts', async () => {
    const { service, project, projectMember, user } = fixture();
    await service.invite(id, ownerId, 'student@example.com');
    expect(projectMember.create).toHaveBeenCalledWith({ data: { projectId: id, userId: 'other-user', status: 'PENDING' } });
    user.findFirst.mockResolvedValue({ id: ownerId });
    await expect(service.invite(id, ownerId, 'student@example.com')).rejects.toThrow('another active');
    project.findFirst.mockResolvedValue(null);
    await expect(service.invite(id, ownerId, 'student@example.com')).rejects.toThrow('Project not found');
    expect(projectMember.create).toHaveBeenCalledTimes(1);
  });

  it('invites by immutable user ID with the same owner and verified-member checks', async () => {
    const { service, user, projectMember } = fixture();
    await service.inviteUser(id, ownerId, 'other-user');
    expect(user.findFirst).toHaveBeenCalledWith({ where: {
      id: 'other-user', status: 'ACTIVE', emailVerifiedAt: { not: null },
    }, select: { id: true } });
    expect(projectMember.create).toHaveBeenCalledWith({
      data: { projectId: id, userId: 'other-user', status: 'PENDING' },
    });
  });

  it.each(['declined', 'left'])('allows a new pending invitation after a member %s', async (previousAction) => {
    const { service, projectMember } = fixture();
    const memberId = 'old-membership';
    if (previousAction === 'declined') {
      await service.respond(memberId, 'other-user', false);
    } else {
      await service.leave(memberId, 'other-user');
    }
    expect(projectMember.updateMany).toHaveBeenLastCalledWith(expect.objectContaining({
      data: expect.objectContaining({ status: 'DECLINED' }),
    }));
    projectMember.create.mockRejectedValueOnce(new Prisma.PrismaClientKnownRequestError(
      'Unique membership', { code: 'P2002', clientVersion: '7.10.1' },
    ));
    await expect(service.invite(id, ownerId, 'student@example.com')).resolves.toEqual({ invited: true });
    expect(projectMember.updateMany).toHaveBeenLastCalledWith({
      where: { projectId: id, userId: 'other-user', status: 'DECLINED',
        project: { ownerId, archivedAt: null },
        user: { status: 'ACTIVE', emailVerifiedAt: { not: null } } },
      data: { id: expect.any(String), status: 'PENDING', createdAt: expect.any(Date), respondedAt: null },
    });
    const newId = projectMember.updateMany.mock.calls.at(-1)![0].data.id;
    expect(newId).not.toBe(memberId);
    // A stale response cannot act on the renewed invitation's new ID.
    projectMember.updateMany.mockResolvedValueOnce({ count: 0 });
    await expect(service.respond(memberId, 'other-user', true)).rejects.toThrow('no longer available');
    await expect(service.respond(newId, 'other-user', true)).resolves.toEqual({ accepted: true });
    expect(projectMember.updateMany).toHaveBeenLastCalledWith(expect.objectContaining({
      where: expect.objectContaining({ id: newId, userId: 'other-user', status: 'PENDING' }),
    }));
  });

  it('rejects duplicate invitations without resetting pending or accepted memberships', async () => {
    const { service, projectMember } = fixture();
    projectMember.create.mockRejectedValue(new Prisma.PrismaClientKnownRequestError(
      'Unique membership', { code: 'P2002', clientVersion: '7.10.1' },
    ));
    projectMember.updateMany.mockResolvedValue({ count: 0 });
    await expect(service.invite(id, ownerId, 'student@example.com')).rejects.toThrow(
      'This member already has an invitation or membership',
    );
    expect(projectMember.updateMany).toHaveBeenCalledTimes(1);
    expect(projectMember.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ status: 'DECLINED', projectId: id, userId: 'other-user' }),
    }));
  });

  it('propagates unexpected invitation database failures instead of renewing a membership', async () => {
    const { service, projectMember } = fixture();
    projectMember.create.mockRejectedValue(new Error('Database unavailable'));
    await expect(service.invite(id, ownerId, 'student@example.com')).rejects.toThrow('Database unavailable');
    expect(projectMember.updateMany).not.toHaveBeenCalled();
  });

  it('only changes pending invitations belonging to the authenticated recipient', async () => {
    const { service, projectMember } = fixture();
    await service.respond(id, ownerId, true);
    expect(projectMember.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ id, userId: ownerId, status: 'PENDING' }),
      data: expect.objectContaining({ status: 'ACCEPTED' }),
    }));
    projectMember.updateMany.mockResolvedValue({ count: 0 });
    await expect(service.respond(id, ownerId, false)).rejects.toThrow('no longer available');
  });

  it('returns accepted collaborators with a public cover and no management revision', async () => {
    const { service, project } = fixture();
    project.findMany.mockResolvedValue([{ ...draft, owner: { ...owner, id: 'other-user' },
      media: [{ id: 'cover' }], status: ProjectStatus.APPROVED, rejectionReason: 'private' }]);
    const result = await service.mine(ownerId, {});
    expect(result.items[0]).toMatchObject({ canManage: false, revision: null, rejectionReason: null,
      coverImageUrl: '/projects/' + id + '/images/cover' });
  });

  it('counts the entire visible tab independently of pagination and filters', async () => {
    const { service, project } = fixture();
    project.groupBy.mockResolvedValue([{ categoryId: 1, _count: { _all: 24 } }]);
    const published = await service.approved({ page: 1, limit: 12, categoryId: 2, q: 'test' });
    expect(published.categoryCounts).toEqual({ 1: 24 });
    expect(project.groupBy).toHaveBeenLastCalledWith({
      by: ['categoryId'], _count: { _all: true },
      where: { status: ProjectStatus.APPROVED, archivedAt: null, publishedAt: { not: null },
        owner: { status: 'ACTIVE', emailVerifiedAt: { not: null } } },
    });
    await service.approved({}, ownerId);
    expect(project.groupBy).toHaveBeenLastCalledWith(expect.objectContaining({
      where: expect.objectContaining({ status: ProjectStatus.APPROVED,
        reactions: { some: { userId: ownerId, type: 'SAVE' } } }),
    }));
    await service.mine(ownerId, {});
    expect(project.groupBy).toHaveBeenLastCalledWith(expect.objectContaining({
      where: expect.objectContaining({ archivedAt: null, OR: expect.arrayContaining([{ ownerId }]) }),
    }));
    project.groupBy.mockClear();
    await service.approved({ page: 2 });
    expect(project.groupBy).not.toHaveBeenCalled();
  });

  it('returns a private cover path only in the authenticated owner list', async () => {
    const { service, project } = fixture();
    const coverId = '98a5b4b8-00a1-4510-87ba-f0e08060c300';
    project.findMany.mockResolvedValue([{ ...draft, owner, media: [{ id: coverId }] }]);
    const result = await service.mine(ownerId, {});
    expect(project.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ archivedAt: null, OR: expect.arrayContaining([{ ownerId }]) }),
      select: expect.objectContaining({
        media: { where: { type: 'IMAGE', isCover: true }, select: { id: true }, take: 1 },
      }),
    }));
    expect(result.items[0]).toMatchObject({
      id, coverImageUrl: '/projects/' + id + '/private-images/' + coverId,
    });
    expect(result.items[0]).not.toHaveProperty('media');
    const published = await service.approved({});
    expect(published.items[0].coverImageUrl).toBe('/projects/' + id + '/images/' + coverId);
  });

  it('scopes public portfolio pages and counts to the requested owner', async () => {
    const { service, project } = fixture();
    await service.approved({ page: 1, limit: 3 }, undefined, ownerId);
    const scope = {
      AND: [{ OR: [{ ownerId }, { members: { some: { userId: ownerId, status: 'ACCEPTED', user: { status: 'ACTIVE', emailVerifiedAt: { not: null } } } } }] }],
      status: ProjectStatus.APPROVED, archivedAt: null,
      publishedAt: { not: null },
      owner: { status: 'ACTIVE', emailVerifiedAt: { not: null } },
    };
    expect(project.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: scope, skip: 0, take: 4,
      orderBy: [{ publishedAt: 'desc' }, { id: 'desc' }],
    }));
    expect(project.groupBy).toHaveBeenCalledWith(expect.objectContaining({ where: scope }));
    await service.approved({ page: 2, limit: 3 }, undefined, ownerId);
    expect(project.findMany).toHaveBeenLastCalledWith(expect.objectContaining({
      where: scope, skip: 3, take: 4,
    }));
  });

  it('scopes saved projects to the current user and public visibility', async () => {
    const { service, project, projectReaction } = fixture();
    await service.approved({ page: 1, limit: 12 }, ownerId);
    expect(project.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({
        status: ProjectStatus.APPROVED, archivedAt: null, publishedAt: { not: null },
        reactions: { some: { userId: ownerId, type: 'SAVE' } },
      }),
    }));
    await expect(service.savedIds(ownerId)).resolves.toEqual({ items: [id] });
    expect(projectReaction.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ userId: ownerId, type: 'SAVE',
        project: expect.objectContaining({ status: ProjectStatus.APPROVED, archivedAt: null }) }),
    }));
  });

  it('saves only public projects and removes only the authenticated user bookmark', async () => {
    const { service, project, projectReaction } = fixture();
    project.findFirst.mockResolvedValue(null);
    await expect(service.setSaved(id, ownerId, true)).rejects.toThrow('Project not found');
    expect(projectReaction.upsert).not.toHaveBeenCalled();
    project.findFirst.mockResolvedValue(draft);
    await expect(service.setSaved(id, ownerId, true)).resolves.toEqual({ saved: true });
    expect(projectReaction.upsert).toHaveBeenCalledWith({
      where: { projectId_userId_type: { projectId: id, userId: ownerId, type: 'SAVE' } },
      create: { projectId: id, userId: ownerId, type: 'SAVE' }, update: {},
    });
    await expect(service.setSaved(id, ownerId, false)).resolves.toEqual({ saved: false });
    expect(projectReaction.deleteMany).toHaveBeenCalledWith({
      where: { projectId: id, userId: ownerId, type: 'SAVE' },
    });
  });

  it('returns only active hardware categories', async () => {
    const { service, category } = fixture();
    await service.categories();
    expect(category.findMany).toHaveBeenCalledWith(expect.objectContaining({ where: { active: true } }));
  });

  it('creates a draft owned by the authenticated user and normalizes input', async () => {
    const { service, project } = fixture();
    await service.create(ownerId, body);
    expect(project.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        ownerId, status: ProjectStatus.DRAFT, title: 'CNC prototype', technologies: ['Arduino', 'Python'],
      }),
    }));
  });

  it('rejects an inactive or missing category', async () => {
    const { service, project, category } = fixture();
    category.findFirst.mockResolvedValue(null);
    await expect(service.create(ownerId, body)).rejects.toThrow('Select an active hardware category');
    expect(project.create).not.toHaveBeenCalled();
  });

  it('restricts public reads to approved, published, non-archived projects', async () => {
    const { service, project } = fixture();
    await service.approved({ page: 2, limit: 5 });
    expect(project.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({
        status: ProjectStatus.APPROVED, archivedAt: null, publishedAt: { not: null },
        owner: { status: 'ACTIVE', emailVerifiedAt: { not: null } },
      }),
      skip: 5, take: 6,
    }));
    project.findFirst.mockResolvedValueOnce({...draft,media:[{id:'cover'}]});
    const detail = await service.detail(id);
    expect(detail.coverImageUrl).toBe('/projects/'+id+'/images/cover');
    expect(project.findFirst).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ id, status: ProjectStatus.APPROVED, archivedAt: null }),
    }));
  });

  it('does not expose private moderation or owner email fields in public results', async () => {
    const { service, project } = fixture();
    await service.approved({});
    const select = project.findMany.mock.calls[0][0].select;
    expect(select.rejectionReason).toBeUndefined();
    expect(select.revision).toBeUndefined();
    expect(select.owner.select).toEqual({ id: true, name: true, username: true, status: true,
      photos: { where: { kind: 'AVATAR' }, select: { version: true }, take: 1 } });
    expect(select.owner.select.email).toBeUndefined();
    expect(select.owner.select.photos.select.bytes).toBeUndefined();
  });

  it('returns versioned avatar paths for project authors without exposing raw photo records', async () => {
    const { service, project } = fixture();
    const version = 'photo-version';
    project.findMany.mockResolvedValue([{ ...draft, owner: { ...owner, photos: [{ version }] }, media: [],
      members: [{ user: { ...owner, id: 'teammate', username: 'team.member' } }] }]);
    const result = await service.approved({});
    expect(result.items[0].owner).toEqual({ id: ownerId, name: 'Owner', username: 'project.owner',
      avatarUrl: '/profiles/' + ownerId + '/photos/avatar/' + version });
    expect(result.items[0].members[0].user).toMatchObject({ id: 'teammate', username: 'team.member', avatarUrl: null });
  });

  it('blocks edits and archives for non-owners', async () => {
    const { service, project } = fixture();
    project.findFirst.mockResolvedValue(null);
    await expect(service.edit(id, ownerId, { ...body, revision: 0 })).rejects.toThrow('Project not found');
    await expect(service.archive(id, ownerId, 0)).rejects.toThrow('Project not found');
    expect(project.findFirst).toHaveBeenCalledWith(expect.objectContaining({ where: { id, ownerId, archivedAt: null } }));
    expect(project.updateMany).not.toHaveBeenCalled();
  });

  it('rejects stale revisions', async () => {
    const { service, project } = fixture();
    await expect(service.edit(id, ownerId, { ...body, revision: 1 })).rejects.toThrow('Project changed');
    expect(project.updateMany).not.toHaveBeenCalled();
  });

  it('unpublishes approved edits and uses atomic revision checks', async () => {
    const { service, project } = fixture();
    project.findFirst.mockResolvedValue({ ...draft, status: ProjectStatus.APPROVED });
    await expect(service.edit(id, ownerId, { ...body, revision: 0 })).resolves.toMatchObject({ revision: 1, status: ProjectStatus.DRAFT });
    expect(project.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { id, ownerId, archivedAt: null, revision: 0 },
      data: expect.objectContaining({ status: ProjectStatus.DRAFT, publishedAt: null, revision: { increment: 1 } }),
    }));
  });

  it('requires descriptions before submission', async () => {
    const { service, project } = fixture();
    project.findFirst.mockResolvedValue({ ...draft, description: '' });
    await expect(service.submit(id, ownerId, 0)).rejects.toThrow('Add a short and full project description');
    expect(project.updateMany).not.toHaveBeenCalled();
  });

  it('submits only with an active category, cover image and hardware component', async () => {
    const { service, project } = fixture();
    await expect(service.submit(id, ownerId, 0)).resolves.toMatchObject({ status: ProjectStatus.PENDING, revision: 1 });
    expect(project.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({
        id, ownerId, revision: 0, category: { active: true },
        media: { some: { type: 'IMAGE', isCover: true } }, components: { some: {} },
      }),
      data: expect.objectContaining({ status: ProjectStatus.PENDING }),
    }));
    project.updateMany.mockResolvedValue({ count: 0 });
    await expect(service.submit(id, ownerId, 0)).rejects.toThrow('cover image and at least one hardware component');
  });

  it('archives without deleting the project', async () => {
    const { service, project } = fixture();
    await expect(service.archive(id, ownerId, 0)).resolves.toMatchObject({ archived: true, revision: 1 });
    expect(project.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { id, ownerId, archivedAt: null, revision: 0 },
      data: expect.objectContaining({ archivedAt: expect.any(Date), publishedAt: null }),
    }));
  });

  it('rejects a concurrent edit when the revision predicate no longer matches', async () => {
    const { service, project } = fixture();
    project.updateMany.mockResolvedValue({ count: 0 });
    await expect(service.edit(id, ownerId, { ...body, revision: 0 })).rejects.toThrow('Project changed');
  });
});
