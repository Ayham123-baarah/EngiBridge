import {
  BadRequestException, ConflictException, ForbiddenException, Injectable, NotFoundException,
} from '@nestjs/common';
import { Prisma, ProjectStatus, Role } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { audited } from '../admin/admin-audit.js';
import type { ArchiveProjectDto, ModerationListQuery, ReviewProjectDto, RestoreProjectDto } from './dto/project-moderation.dto.js';

import { reportHiddenProjectReason } from './project-moderation-policy.js';

type Actor = { sub: string; role: string };

const reviewable: Prisma.ProjectWhereInput = {
  archivedAt: null,
  status: { in: [ProjectStatus.PENDING, ProjectStatus.APPROVED, ProjectStatus.REJECTED] },
};

const listSelect = {
  id: true, title: true, shortDescription: true, type: true, status: true,
  revision: true, rejectionReason: true, createdAt: true, updatedAt: true, publishedAt: true,
  owner: { select: { id: true, name: true, status: true } },
  category: { select: { id: true, name: true, active: true } },
  _count: { select: { components: true, media: true, resources: true } },
} satisfies Prisma.ProjectSelect;

const detailSelect = {
  ...listSelect,
  description: true, problem: true, solution: true, university: true,
  technologies: true, processor: true, estimatedBuildCostIls: true,
  components: { orderBy: [{ sortOrder: 'asc' }, { id: 'asc' }], select: {
    id: true, componentName: true, quantity: true, notes: true,
    catalogComponentId: true, marketplaceListingId: true,
  } },
  media: { orderBy: [{ sortOrder: 'asc' }, { id: 'asc' }], select: {
    id: true, type: true, isCover: true, externalUrl: true,
  } },
  resources: { select: { id: true, title: true, type: true, externalUrl: true } },
  members: { where: { status: { in: ['ACCEPTED', 'EXTERNAL'] } }, select: {
    id: true, externalName: true, role: true, user: { select: { id: true, name: true } },
  } },
} satisfies Prisma.ProjectSelect;

@Injectable()
export class ProjectModerationService {
  constructor(private readonly prisma: PrismaService) {}

  private requireModerator(actor: Actor) {
    if (actor.role !== Role.ADMIN && actor.role !== Role.OWNER) {
      throw new ForbiddenException('Insufficient permissions');
    }
  }

  async list(actor: Actor, query: ModerationListQuery) {
    this.requireModerator(actor);
    const page = query.page ?? 1;
    const limit = query.limit ?? 20;
    const q = query.q?.trim();
    const items = await this.prisma.project.findMany({
      where: {
        ...reviewable, status: query.status ?? ProjectStatus.PENDING,
        ...(query.categoryId !== undefined ? { categoryId: query.categoryId } : {}),
        ...(query.type !== undefined ? { type: query.type } : {}),
        ...(q ? { OR: [
          { title: { contains: q, mode: 'insensitive' } },
          { owner: { name: { contains: q, mode: 'insensitive' } } },
        ] } : {}),
      },
      orderBy: [{ updatedAt: 'asc' }, { id: 'asc' }],
      skip: (page - 1) * limit, take: limit + 1, select: listSelect,
    });
    return { items: items.slice(0, limit), page, limit, hasMore: items.length > limit };
  }

  async detail(actor: Actor, id: string) {
    this.requireModerator(actor);
    const project = await this.prisma.project.findFirst({
      where: { id, ...reviewable }, select: detailSelect,
    });
    if (!project) throw new NotFoundException('Project not found');
    return {
      ...project,
      canRestore: actor.role === Role.OWNER && project.owner.id !== actor.sub &&
        project.status === ProjectStatus.REJECTED && project.rejectionReason === reportHiddenProjectReason,
    };
  }

  async review(actor: Actor, id: string, body: ReviewProjectDto) {
    this.requireModerator(actor);
    if (body.status !== 'APPROVED' && body.status !== 'REJECTED') {
      throw new BadRequestException('Invalid review decision');
    }
    const reason = body.rejectionReason?.trim() ?? '';
    const approve = body.status === 'APPROVED';
    if (!approve && !reason) throw new BadRequestException('A rejection reason is required');
    if (approve && reason) throw new BadRequestException('Approval cannot include a rejection reason');
    return audited(this.prisma, actor, approve ? 'project.approved' : 'project.rejected', async tx => {
      const project = await tx.project.findFirst({
        where: { id, ...reviewable },
        select: { id: true, title: true, ownerId: true, revision: true, status: true,
          description: true, shortDescription: true },
      });
      if (!project) throw new NotFoundException('Project not found');
      if (project.ownerId === actor.sub) throw new ForbiddenException('You cannot review your own project');
      if (project.status !== ProjectStatus.PENDING || project.revision !== body.revision) {
        throw new ConflictException('Project changed; refresh and review again');
      }
      if (approve && (!project.description.trim() || !project.shortDescription.trim())) {
        throw new BadRequestException('Project descriptions are required');
      }
      const result = await tx.project.updateMany({
        where: {
          id, archivedAt: null, status: ProjectStatus.PENDING, revision: body.revision,
          ...(approve ? {
            category: { active: true },
            owner: { status: 'ACTIVE', emailVerifiedAt: { not: null } },
            media: { some: { type: 'IMAGE', isCover: true } },
            components: { some: {} },
          } : {}),
        },
        data: {
          status: body.status, rejectionReason: approve ? null : reason,
          publishedAt: approve ? new Date() : null, revision: { increment: 1 },
        },
      });
      if (result.count !== 1) throw new ConflictException('Project changed or no longer meets publication requirements');
      return { id, title: project.title, status: body.status, revision: body.revision + 1 };
    }, approve ? '' : reason);
  }

  async restore(actor: Actor, id: string, body: RestoreProjectDto) {
    if (actor.role !== Role.OWNER) throw new ForbiddenException('Only the platform owner can restore a project');
    const reason = body.reason.trim();
    if (!reason || reason.length > 500) throw new BadRequestException('A restoration reason is required');
    return audited(this.prisma, actor, 'project.restored', async tx => {
      const project = await tx.project.findFirst({
        where: {id, ...reviewable},
        select: {id:true,title:true,ownerId:true,revision:true,status:true,rejectionReason:true,
          description:true,shortDescription:true},
      });
      if (!project) throw new NotFoundException('Project not found');
      if (project.ownerId === actor.sub) throw new ForbiddenException('You cannot restore your own project');
      if (project.status !== ProjectStatus.REJECTED || project.revision !== body.revision ||
          project.rejectionReason !== reportHiddenProjectReason) {
        throw new ConflictException('Only the current report-hidden project revision can be restored');
      }
      const reportDecision = await tx.adminAuditEvent.findFirst({
        where:{action:'project.report.hidden',targetId:id},select:{id:true},
      });
      if (!reportDecision) throw new ConflictException('No recorded report-hide decision for this project');
      if (!project.description.trim() || !project.shortDescription.trim()) {
        throw new BadRequestException('Project descriptions are required');
      }
      const result = await tx.project.updateMany({
        where:{id,archivedAt:null,status:ProjectStatus.REJECTED,revision:body.revision,
          rejectionReason:reportHiddenProjectReason,
          category:{active:true},owner:{status:'ACTIVE',emailVerifiedAt:{not:null}},
          media:{some:{type:'IMAGE',isCover:true}},components:{some:{}}},
        data:{status:ProjectStatus.APPROVED,rejectionReason:null,publishedAt:new Date(),
          revision:{increment:1}},
      });
      if (result.count !== 1) throw new ConflictException('Project changed or no longer meets publication requirements');
      return {id,title:project.title,status:ProjectStatus.APPROVED,revision:body.revision+1};
    }, reason);
  }

  async archive(actor: Actor, id: string, body: ArchiveProjectDto) {
    this.requireModerator(actor);
    const reason = body.reason.trim();
    if (!reason) throw new BadRequestException('An archive reason is required');
    return audited(this.prisma, actor, 'project.archived', async tx => {
      const project = await tx.project.findFirst({
        where: { id, ...reviewable }, select: { id: true, title: true, revision: true },
      });
      if (!project) throw new NotFoundException('Project not found');
      if (project.revision !== body.revision) throw new ConflictException('Project changed; refresh and retry');
      const result = await tx.project.updateMany({
        where: { id, ...reviewable, revision: body.revision },
        data: { archivedAt: new Date(), publishedAt: null, revision: { increment: 1 } },
      });
      if (result.count !== 1) throw new ConflictException('Project changed; refresh and retry');
      return { id, title: project.title, archived: true, revision: body.revision + 1 };
    }, reason);
  }
}
