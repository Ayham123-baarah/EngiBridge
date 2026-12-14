import {
  BadRequestException, ConflictException, Injectable, NotFoundException,
} from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { memberPhotoSelect, presentMember } from '../auth/member-identity.js';
import { Prisma, ProjectStatus } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import type { CreateProjectDto, EditProjectDto, ProjectListQuery, ProjectCommentDto, ProjectCommentQuery } from './dto/project.dto.js';

import type { CommunityReportDto } from '../community/community.dto.js';

const activeMemberUser = { status: 'ACTIVE' as const, emailVerifiedAt: { not: null } };
const memberIdentity = memberPhotoSelect;
const acceptedMember = (userId: string): Prisma.ProjectWhereInput => ({
  members: { some: { userId, status: 'ACCEPTED', user: activeMemberUser } },
});
const publicSelect = {
  id: true, title: true, shortDescription: true, description: true,
  problem: true, solution: true, type: true, university: true,
  technologies: true, processor: true, estimatedBuildCostIls: true,
  publishedAt: true, category: { select: { id: true, name: true } },
  owner: { select: memberIdentity },
  members: { where: { status: 'ACCEPTED', user: activeMemberUser },
    select: { user: { select: memberIdentity } }, orderBy: { createdAt: 'asc' } },
} satisfies Prisma.ProjectSelect;

const privateSelect = {
  ...publicSelect, categoryId: true, status: true, rejectionReason: true,
  revision: true, createdAt: true, updatedAt: true,
} satisfies Prisma.ProjectSelect;

type PublicMember = Prisma.UserGetPayload<{ select: typeof memberIdentity }>;
function presentProject<T extends { owner: PublicMember; members: { user: PublicMember | null }[] }>(project: T) {
  const { owner, members, ...rest } = project;
  return { ...rest, owner: presentMember(owner),
    members: members.flatMap(({ user }) => user ? [{ user: presentMember(user) }] : []) };
}

const publicWhere: Prisma.ProjectWhereInput = {
  status: ProjectStatus.APPROVED, archivedAt: null, publishedAt: { not: null },
  owner: { status: 'ACTIVE', emailVerifiedAt: { not: null } },
};

// Keep social interactions consistent with the community's mutual block policy.
const visibleLiker = (actor: string): Prisma.UserWhereInput => ({
  ...activeMemberUser,
  communityBlocks: { none: { blockedId: actor } },
  communityBlockedBy: { none: { blockerId: actor } },
});

@Injectable()
export class ProjectsService {
  constructor(private readonly prisma: PrismaService) {}

  categories() {
    return this.prisma.projectCategory.findMany({
      where: { active: true },
      orderBy: [{ sortOrder: 'asc' }, { id: 'asc' }],
      select: { id: true, name: true },
    });
  }

  // Count the entire visible tab, not the current page or active filters.
  private async categoryCounts(where: Prisma.ProjectWhereInput) {
    const rows = await this.prisma.project.groupBy({
      by: ['categoryId'], where, _count: { _all: true },
    });
    return Object.fromEntries(rows.map(row => [row.categoryId, row._count._all]));
  }

  async approved(query: ProjectListQuery, savedBy?: string, ownerId?: string) {
    const page = query.page ?? 1;
    const limit = query.limit ?? 20;
    const q = query.q?.trim();
    const scope: Prisma.ProjectWhereInput = {
      ...publicWhere,
      ...(ownerId !== undefined ? { AND: [{ OR: [{ ownerId }, acceptedMember(ownerId)] }] } : {}),
      ...(savedBy ? { reactions: { some: { userId: savedBy, type: 'SAVE' as const } } } : {}),
    };
    const items = await this.prisma.project.findMany({
      where: {
        ...scope,
        ...(query.categoryId !== undefined ? { categoryId: query.categoryId } : {}),
        ...(query.type !== undefined ? { type: query.type } : {}),
        ...(q ? { OR: [
          { title: { contains: q, mode: 'insensitive' } },
          { shortDescription: { contains: q, mode: 'insensitive' } },
        ] } : {}),
      },
      orderBy: [{ publishedAt: 'desc' }, { id: 'desc' }],
      skip: (page - 1) * limit, take: limit + 1,
      select: {
        ...publicSelect,
        media: { where: { type: 'IMAGE', isCover: true }, select: { id: true }, take: 1 },
      },
    });
    return {
      items: items.slice(0, limit).map(({ media, ...project }) => ({
        ...presentProject(project),
        coverImageUrl: media[0] ? '/projects/' + project.id + '/images/' + media[0].id : null,
      })),
      page, limit, hasMore: items.length > limit,
      ...(page === 1 ? { categoryCounts: await this.categoryCounts(scope) } : {}),
    };
  }

  async savedIds(userId: string) {
    const rows = await this.prisma.projectReaction.findMany({
      where: { userId, type: 'SAVE', project: publicWhere },
      select: { projectId: true },
    });
    return { items: rows.map(row => row.projectId) };
  }

  async setSaved(id: string, userId: string, saved: boolean) {
    if (saved) {
      const project = await this.prisma.project.findFirst({
        where: { id, ...publicWhere }, select: { id: true },
      });
      if (!project) throw new NotFoundException('Project not found');
      await this.prisma.projectReaction.upsert({
        where: { projectId_userId_type: { projectId: id, userId, type: 'SAVE' } },
        create: { projectId: id, userId, type: 'SAVE' }, update: {},
      });
    } else {
      await this.prisma.projectReaction.deleteMany({
        where: { projectId: id, userId, type: 'SAVE' },
      });
    }
    return { saved };
  }

  private async requireLikeableProject(id: string, actor: string) {
    const project = await this.prisma.project.findFirst({
      where: { id, ...publicWhere, owner: visibleLiker(actor) }, select: { id: true },
    });
    if (!project) throw new NotFoundException('Project not found');
  }

  private async readLikeState(id: string, actor: string) {
    const where: Prisma.ProjectReactionWhereInput = {
      projectId: id, type: 'LIKE', user: visibleLiker(actor),
    };
    const [count, mine] = await Promise.all([
      this.prisma.projectReaction.count({ where }),
      this.prisma.projectReaction.count({ where: { ...where, userId: actor } }),
    ]);
    return { count, liked: mine > 0 };
  }

  async likeState(id: string, actor: string) {
    await this.requireLikeableProject(id, actor);
    return this.readLikeState(id, actor);
  }

  async setLiked(id: string, actor: string, liked: boolean) {
    await this.requireLikeableProject(id, actor);
    if (liked) {
      await this.prisma.projectReaction.upsert({
        where: { projectId_userId_type: { projectId: id, userId: actor, type: 'LIKE' } },
        create: { projectId: id, userId: actor, type: 'LIKE' }, update: {},
      });
    } else {
      await this.prisma.projectReaction.deleteMany({
        where: { projectId: id, userId: actor, type: 'LIKE' },
      });
    }
    return this.readLikeState(id, actor);
  }

  async likes(id: string, actor: string, page = 1) {
    await this.requireLikeableProject(id, actor);
    const limit = 20;
    const rows = await this.prisma.projectReaction.findMany({
      where: { projectId: id, type: 'LIKE', user: visibleLiker(actor) },
      orderBy: [{ createdAt: 'desc' }, { userId: 'asc' }],
      skip: (page - 1) * limit, take: limit + 1,
      select: { user: { select: memberPhotoSelect } },
    });
    return { items: rows.slice(0, limit).map(row => presentMember(row.user)), hasMore: rows.length > limit };
  }

  private visibleComment(actor: string): Prisma.ProjectCommentWhereInput {
    return { hiddenAt: null, user: visibleLiker(actor), OR: [
      { parentId: null }, { parent: { hiddenAt: null, user: visibleLiker(actor) } },
    ] };
  }

  async comments(id: string, actor: string, query: ProjectCommentQuery) {
    await this.requireLikeableProject(id, actor);
    const parentId = query.parentId ?? null;
    if (parentId && !await this.prisma.projectComment.findFirst({
      where: { id: parentId, projectId: id, parentId: null, ...this.visibleComment(actor) },
      select: { id: true },
    })) throw new NotFoundException('Comment not found');
    const limit = 20;
    const visibility = this.visibleComment(actor);
    const [totalCount, rows] = await Promise.all([
      this.prisma.projectComment.count({where:{projectId:id,...visibility}}),
      this.prisma.projectComment.findMany({
      where: { projectId: id, parentId, ...visibility },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      skip: ((query.page ?? 1) - 1) * limit, take: limit + 1,
      select: { id: true, parentId: true, body: true, createdAt: true,
        user: { select: memberPhotoSelect },
        likes: {where:{userId:actor},select:{userId:true},take:1},
        _count: { select: { replies: { where: visibility }, likes: {where:{user:visibleLiker(actor)}} } } },
      }),
    ]);
    return { totalCount, items: rows.slice(0, limit).map(({user, _count, likes, ...row}) => ({
      ...row, author: presentMember(user), replyCount: _count.replies,
      likeCount: _count.likes, liked: likes.length > 0,
    })), hasMore: rows.length > limit };
  }

  async comment(id: string, actor: string, dto: ProjectCommentDto) {
    await this.requireLikeableProject(id, actor);
    const body = dto.body.trim();
    if (!body || body.length > 2000) throw new BadRequestException('Invalid comment');
    if (dto.parentId && !await this.prisma.projectComment.findFirst({
      where: { id: dto.parentId, projectId: id, parentId: null, ...this.visibleComment(actor) },
      select: { id: true },
    })) throw new NotFoundException('Comment not found');
    const recent = await this.prisma.projectComment.count({
      where: { userId: actor, createdAt: { gte: new Date(Date.now() - 60000) } },
    });
    if (recent >= 10) throw new BadRequestException('Too many comments; please retry later');
    return this.prisma.projectComment.create({
      data: { projectId: id, userId: actor, body, parentId: dto.parentId ?? null },
      select: { id: true },
    });
  }

  async setCommentLiked(id: string, commentId: string, actor: string, liked: boolean) {
    await this.requireLikeableProject(id, actor);
    const target = await this.prisma.projectComment.findFirst({
      where:{id:commentId,projectId:id,...this.visibleComment(actor)},select:{id:true},
    });
    if (!target) throw new NotFoundException('Comment not found');
    const key = {commentId,userId:actor};
    if (liked) {
      await this.prisma.projectCommentLike.upsert({
        where:{commentId_userId:key},create:key,update:{},
      });
    } else {
      await this.prisma.projectCommentLike.deleteMany({where:key});
    }
    const where = {commentId,user:visibleLiker(actor)};
    const [count,mine] = await Promise.all([
      this.prisma.projectCommentLike.count({where}),
      this.prisma.projectCommentLike.count({where:{...where,userId:actor}}),
    ]);
    return {count,liked:mine>0};
  }

  async deleteComment(id: string, commentId: string, actor: string) {
    await this.requireLikeableProject(id, actor);
    // Soft deletion hides the thread through the parent visibility predicate.
    const result = await this.prisma.projectComment.updateMany({
      where: { id: commentId, projectId: id, userId: actor, hiddenAt: null },
      data: { hiddenAt: new Date() },
    });
    if (!result.count) throw new NotFoundException('Comment not found');
    return { deleted: true };
  }

  async report(id: string, actor: string, dto: CommunityReportDto, commentId?: string) {
    await this.requireLikeableProject(id, actor);
    const target = commentId ? await this.prisma.projectComment.findFirst({
      where: { id: commentId, projectId: id, ...this.visibleComment(actor) },
      select: { userId: true },
    }) : await this.prisma.project.findFirst({
      where: { id, ...publicWhere, owner: visibleLiker(actor) }, select: { ownerId: true },
    });
    if (!target) throw new NotFoundException('Content not found');
    if (('userId' in target ? target.userId : target.ownerId) === actor)
      throw new BadRequestException('Cannot report your own content');
    const key = { reporterId: actor, targetKind: commentId ? 'PROJ_COMMENT' : 'PROJECT', targetId: commentId ?? id };
    return this.prisma.communityReport.upsert({
      where: { reporterId_targetKind_targetId: key }, create: { ...key, reason: dto.reason, detail: dto.detail?.trim() ?? '' },
      update: {}, select: { id: true, resolvedAt: true },
    });
  }

  async detail(id: string) {
    const project = await this.prisma.project.findFirst({
      where: { id, ...publicWhere },
      select: {...publicSelect, media:{where:{type:'IMAGE',isCover:true},select:{id:true},take:1}},
    });
    if (!project) throw new NotFoundException('Project not found');
    const {media,...rest} = project;
    return {...presentProject(rest),coverImageUrl:media[0] ? '/projects/'+id+'/images/'+media[0].id : null};
  }

  async mine(ownerId: string, query: ProjectListQuery) {
    const page = query.page ?? 1;
    const limit = query.limit ?? 20;
    const q = query.q?.trim();
    const scope: Prisma.ProjectWhereInput = { archivedAt: null, OR: [
      { ownerId }, { ...publicWhere, ...acceptedMember(ownerId) },
    ] };
    const items = await this.prisma.project.findMany({
      where: {
        ...scope,
        ...(query.categoryId !== undefined ? { categoryId: query.categoryId } : {}),
        ...(query.type !== undefined ? { type: query.type } : {}),
        ...(q ? { title: { contains: q, mode: 'insensitive' } } : {}),
      },
      orderBy: [{ updatedAt: 'desc' }, { id: 'desc' }],
      skip: (page - 1) * limit, take: limit + 1,
      select: {
        ...privateSelect,
        media: { where: { type: 'IMAGE', isCover: true }, select: { id: true }, take: 1 },
      },
    });
    return {
      items: items.slice(0, limit).map(({ media, ...project }) => {
        const canManage = project.owner.id === ownerId;
        return {
          ...presentProject(project), canManage,
          revision: canManage ? project.revision : null,
          rejectionReason: canManage ? project.rejectionReason : null,
          coverImageUrl: media[0] ? '/projects/' + project.id +
            (canManage ? '/private-images/' : '/images/') + media[0].id : null,
        };
      }),
      page, limit, hasMore: items.length > limit,
      ...(page === 1 ? { categoryCounts: await this.categoryCounts(scope) } : {}),
    };
  }

  async mineDetail(id: string, ownerId: string) {
    const project = await this.prisma.project.findFirst({
      where: { id, ownerId, archivedAt: null }, select: privateSelect,
    });
    if (!project) throw new NotFoundException('Project not found');
    return presentProject(project);
  }

  private async teamOwner(id: string, ownerId: string) {
    const project = await this.prisma.project.findFirst({
      where: { id, ownerId, archivedAt: null }, select: { id: true },
    });
    if (!project) throw new NotFoundException('Project not found');
  }

  async team(id: string, ownerId: string) {
    await this.teamOwner(id, ownerId);
    const [rows, owner] = await Promise.all([
      this.prisma.projectMember.findMany({
        where: { projectId: id, userId: { not: null }, status: { in: ['PENDING', 'ACCEPTED', 'DECLINED'] } },
        select: { id: true, status: true, user: { select: memberPhotoSelect } },
        orderBy: { createdAt: 'asc' },
      }),
      this.prisma.user.findFirst({ where: { id: ownerId }, select: memberPhotoSelect }),
    ]);
    return { owner: owner ? presentMember(owner) : null,
      items: rows.map(({ user, ...row }) => ({ ...row, user: user ? presentMember(user) : null })) };
  }

  async invite(id: string, ownerId: string, email: string) {
    return this.inviteMatching(id, ownerId, { email: { equals: email.trim(), mode: 'insensitive' } });
  }

  async inviteUser(id: string, ownerId: string, userId: string) {
    return this.inviteMatching(id, ownerId, { id: userId });
  }

  private async inviteMatching(id: string, ownerId: string, match: Prisma.UserWhereInput) {
    await this.teamOwner(id, ownerId);
    const user = await this.prisma.user.findFirst({
      where: { ...match, ...activeMemberUser },
      select: { id: true },
    });
    if (!user || user.id === ownerId) throw new BadRequestException('Select another active, verified member');
    try {
      await this.prisma.projectMember.create({
        data: { projectId: id, userId: user.id, status: 'PENDING' },
      });
    } catch (error) {
      if (!(error instanceof Prisma.PrismaClientKnownRequestError) || error.code !== 'P2002') {
        throw error;
      }
      // A decline or a departure ends membership, not the ability to invite
      // again. Only revive a declined row; never overwrite a pending or
      // accepted membership, including concurrent invitation attempts.
      // Rotate its ID so stale respond/leave requests cannot affect a new invite.
      const renewed = await this.prisma.projectMember.updateMany({
        where: { projectId: id, userId: user.id, status: 'DECLINED',
          project: { ownerId, archivedAt: null }, user: activeMemberUser },
        data: { id: randomUUID(), status: 'PENDING', createdAt: new Date(), respondedAt: null },
      });
      if (renewed.count !== 1) {
        throw new ConflictException('This member already has an invitation or membership');
      }
    }
    return { invited: true };
  }

  async invitations(userId: string) {
    const rows = await this.prisma.projectMember.findMany({
      where: { userId, status: { in: ['PENDING', 'ACCEPTED'] },
        project: { archivedAt: null, owner: activeMemberUser } },
      select: { id: true, status: true, project: { select: {
        id: true, title: true, status: true, owner: { select: memberPhotoSelect },
      } } },
      orderBy: { createdAt: 'desc' },
    });
    return { items: rows.map(({ project, ...row }) => ({
      ...row, project: { ...project, owner: presentMember(project.owner) },
    })) };
  }

  async respond(memberId: string, userId: string, accept: boolean) {
    const changed = await this.prisma.projectMember.updateMany({
      where: { id: memberId, userId, status: 'PENDING',
        project: { archivedAt: null, owner: activeMemberUser } },
      data: { status: accept ? 'ACCEPTED' : 'DECLINED', respondedAt: new Date() },
    });
    if (changed.count !== 1) throw new NotFoundException('Invitation is no longer available');
    return { accepted: accept };
  }

  async leave(memberId: string, userId: string) {
    const changed = await this.prisma.projectMember.updateMany({
      where: { id: memberId, userId, status: 'ACCEPTED', project: { archivedAt: null } },
      data: { status: 'DECLINED', respondedAt: new Date(), endedByOwner: false },
    });
    if (changed.count !== 1) throw new NotFoundException('Membership is no longer available');
    return { left: true };
  }

  async cancelInvite(id: string, memberId: string, ownerId: string) {
    await this.teamOwner(id, ownerId);
    const removed = await this.prisma.projectMember.deleteMany({
      where: { id: memberId, projectId: id, status: 'PENDING', project: { ownerId, archivedAt: null } },
    });
    if (removed.count !== 1) throw new NotFoundException('Pending invitation is no longer available');
    return { cancelled: true };
  }

  async removeMember(id: string, memberId: string, ownerId: string) {
    await this.teamOwner(id, ownerId);
    const changed = await this.prisma.projectMember.updateMany({
      where: { id: memberId, projectId: id, status: 'ACCEPTED', userId: { not: ownerId },
        project: { ownerId, archivedAt: null } },
      data: { status: 'DECLINED', respondedAt: new Date(), endedByOwner: true },
    });
    if (changed.count !== 1) throw new NotFoundException('Membership is no longer available');
    return { removed: true };
  }

  private async details(body: CreateProjectDto) {
    const title = body.title.trim();
    if (!title) throw new BadRequestException('Project title is required');
    const category = await this.prisma.projectCategory.findFirst({
      where: { id: body.categoryId, active: true }, select: { id: true },
    });
    if (!category) throw new BadRequestException('Select an active hardware category');
    return {
      title, type: body.type, categoryId: category.id,
      shortDescription: body.shortDescription?.trim() ?? '',
      description: body.description?.trim() ?? '',
      problem: body.problem?.trim() ?? '', solution: body.solution?.trim() ?? '',
      university: body.university?.trim() ?? '', processor: body.processor?.trim() ?? '',
      technologies: [...new Set((body.technologies ?? []).map(x => x.trim()).filter(Boolean))],
      estimatedBuildCostIls: body.estimatedBuildCostIls ?? null,
    };
  }

  async create(ownerId: string, body: CreateProjectDto) {
    const details = await this.details(body);
    return presentProject(await this.prisma.project.create({
      data: { ...details, ownerId, status: ProjectStatus.DRAFT },
      select: privateSelect,
    }));
  }

  private async owned(id: string, ownerId: string, revision: number) {
    const project = await this.mineDetail(id, ownerId);
    if (project.revision !== revision) throw new ConflictException('Project changed; refresh and retry');
    return project;
  }

  async edit(id: string, ownerId: string, body: EditProjectDto) {
    await this.owned(id, ownerId, body.revision);
    const details = await this.details(body);
    const result = await this.prisma.project.updateMany({
      where: { id, ownerId, archivedAt: null, revision: body.revision },
      data: {
        ...details, status: ProjectStatus.DRAFT, rejectionReason: null,
        publishedAt: null, revision: { increment: 1 },
      },
    });
    if (result.count !== 1) throw new ConflictException('Project changed; refresh and retry');
    return { id, status: ProjectStatus.DRAFT, revision: body.revision + 1 };
  }

  async submit(id: string, ownerId: string, revision: number) {
    const project = await this.owned(id, ownerId, revision);
    if (project.status !== ProjectStatus.DRAFT && project.status !== ProjectStatus.REJECTED) {
      throw new ConflictException('Only drafts or rejected projects can be submitted');
    }
    if (!project.shortDescription.trim() || !project.description.trim()) {
      throw new BadRequestException('Add a short and full project description');
    }
    // Future child mutations must also bump the parent revision. The atomic
    // predicate prevents submitting an incomplete or stale project.
    const result = await this.prisma.project.updateMany({
      where: {
        id, ownerId, archivedAt: null, revision,
        status: { in: [ProjectStatus.DRAFT, ProjectStatus.REJECTED] },
        category: { active: true },
        media: { some: { type: 'IMAGE', isCover: true } },
        components: { some: {} },
      },
      data: {
        status: ProjectStatus.PENDING, rejectionReason: null,
        publishedAt: null, revision: { increment: 1 },
      },
    });
    if (result.count !== 1) {
      // Distinguish stale requests from incomplete drafts without leaking ownership.
      await this.owned(id, ownerId, revision);
      throw new BadRequestException('Choose an active category, cover image and at least one hardware component');
    }
    return { id, status: ProjectStatus.PENDING, revision: revision + 1 };
  }

  async archive(id: string, ownerId: string, revision: number) {
    await this.owned(id, ownerId, revision);
    const result = await this.prisma.project.updateMany({
      where: { id, ownerId, archivedAt: null, revision },
      data: { archivedAt: new Date(), publishedAt: null, revision: { increment: 1 } },
    });
    if (result.count !== 1) throw new ConflictException('Project changed; refresh and retry');
    return { id, archived: true, revision: revision + 1 };
  }
}
