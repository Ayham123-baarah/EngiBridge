import {
  BadRequestException, ConflictException, Injectable, NotFoundException,
} from '@nestjs/common';
import { Prisma, ProjectStatus } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import type { CreateProjectDto, EditProjectDto, ProjectListQuery } from './dto/project.dto.js';

const publicSelect = {
  id: true, title: true, shortDescription: true, description: true,
  problem: true, solution: true, type: true, university: true,
  technologies: true, processor: true, estimatedBuildCostIls: true,
  publishedAt: true, category: { select: { id: true, name: true } },
  owner: { select: { id: true, name: true } },
} satisfies Prisma.ProjectSelect;

const privateSelect = {
  ...publicSelect, categoryId: true, status: true, rejectionReason: true,
  revision: true, createdAt: true, updatedAt: true,
} satisfies Prisma.ProjectSelect;

const publicWhere: Prisma.ProjectWhereInput = {
  status: ProjectStatus.APPROVED, archivedAt: null, publishedAt: { not: null },
  owner: { status: 'ACTIVE', emailVerifiedAt: { not: null } },
};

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
      ...(ownerId !== undefined ? { ownerId } : {}),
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
        ...project,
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

  async detail(id: string) {
    const project = await this.prisma.project.findFirst({
      where: { id, ...publicWhere }, select: publicSelect,
    });
    if (!project) throw new NotFoundException('Project not found');
    return project;
  }

  async mine(ownerId: string, query: ProjectListQuery) {
    const page = query.page ?? 1;
    const limit = query.limit ?? 20;
    const q = query.q?.trim();
    const scope: Prisma.ProjectWhereInput = { ownerId, archivedAt: null };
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
      items: items.slice(0, limit).map(({ media, ...project }) => ({
        ...project,
        coverImageUrl: media[0] ? '/projects/' + project.id + '/private-images/' + media[0].id : null,
      })),
      page, limit, hasMore: items.length > limit,
      ...(page === 1 ? { categoryCounts: await this.categoryCounts(scope) } : {}),
    };
  }

  async mineDetail(id: string, ownerId: string) {
    const project = await this.prisma.project.findFirst({
      where: { id, ownerId, archivedAt: null }, select: privateSelect,
    });
    if (!project) throw new NotFoundException('Project not found');
    return project;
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
    return this.prisma.project.create({
      data: { ...details, ownerId, status: ProjectStatus.DRAFT },
      select: privateSelect,
    });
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
