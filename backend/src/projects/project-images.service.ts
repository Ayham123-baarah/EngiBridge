import {
  BadRequestException, ConflictException, Injectable, Logger, NotFoundException,
} from '@nestjs/common';
import { Prisma, ProjectStatus } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import type { ListingImageUpload } from '../marketplace/listing-images.js';
import { MAX_PROJECT_IMAGES, readProjectImage, removeProjectImage, storeProjectImage } from './project-image-storage.js';

type Actor = { sub: string; role: string };
const published: Prisma.ProjectWhereInput = {
  status: ProjectStatus.APPROVED, archivedAt: null, publishedAt: { not: null },
  owner: { status: 'ACTIVE', emailVerifiedAt: { not: null } },
};
const select = { id: true, isCover: true, sortOrder: true } satisfies Prisma.ProjectMediaSelect;
const order = [{ sortOrder: 'asc' }, { id: 'asc' }] satisfies Prisma.ProjectMediaOrderByWithRelationInput[];
type ImageRow = Prisma.ProjectMediaGetPayload<{ select: typeof select }>;

function item(id: string, row: ImageRow, privateRead: boolean) {
  return { ...row, url: '/projects/' + id + (privateRead ? '/private-images/' : '/images/') + row.id };
}

@Injectable()
export class ProjectImagesService {
  private readonly logger = new Logger(ProjectImagesService.name);
  constructor(private readonly prisma: PrismaService) {}

  private async owned(id: string, ownerId: string, revision: number) {
    const project = await this.prisma.project.findFirst({
      where: { id, ownerId, archivedAt: null }, select: { revision: true },
    });
    if (!project) throw new NotFoundException('Project not found');
    if (project.revision !== revision) throw new ConflictException('Project changed; refresh and retry');
  }

  private async lock(tx: Prisma.TransactionClient, id: string, ownerId: string, revision: number) {
    const result = await tx.project.updateMany({
      where: { id, ownerId, archivedAt: null, revision },
      data: { status: ProjectStatus.DRAFT, rejectionReason: null, publishedAt: null, revision: { increment: 1 } },
    });
    if (result.count !== 1) throw new ConflictException('Project changed; refresh and retry');
  }

  private async result(tx: Prisma.TransactionClient, id: string, revision: number) {
    const rows = await tx.projectMedia.findMany({ where: { projectId: id, type: 'IMAGE' }, orderBy: order, select });
    return { id, status: ProjectStatus.DRAFT, revision: revision + 1, items: rows.map(row => item(id, row, true)) };
  }

  private async cleanup(id: string, key: string) {
    try { await removeProjectImage(id, key); }
    catch { this.logger.warn('Project image cleanup failed for ' + id); }
  }

  async add(id: string, ownerId: string, revision: number, file: ListingImageUpload) {
    await this.owned(id, ownerId, revision);
    const count = await this.prisma.projectMedia.count({ where: { projectId: id, type: 'IMAGE' } });
    if (count >= MAX_PROJECT_IMAGES) throw new BadRequestException('Choose up to 8 project images');
    const key = await storeProjectImage(id, file);
    try {
      return await this.prisma.$transaction(async tx => {
        await this.lock(tx, id, ownerId, revision);
        const existing = await tx.projectMedia.findMany({
          where: { projectId: id, type: 'IMAGE' }, orderBy: order, select,
        });
        if (existing.length >= MAX_PROJECT_IMAGES) throw new BadRequestException('Choose up to 8 project images');
        await tx.projectMedia.create({ data: {
          projectId: id, type: 'IMAGE', storageKey: key,
          isCover: !existing.some(row => row.isCover),
          sortOrder: existing.length ? Math.max(...existing.map(row => row.sortOrder)) + 1 : 0,
        } });
        return this.result(tx, id, revision);
      });
    } catch (error) {
      await this.cleanup(id, key);
      throw error;
    }
  }

  async cover(id: string, imageId: string, ownerId: string, revision: number) {
    await this.owned(id, ownerId, revision);
    return this.prisma.$transaction(async tx => {
      await this.lock(tx, id, ownerId, revision);
      const target = await tx.projectMedia.findFirst({
        where: { id: imageId, projectId: id, type: 'IMAGE' }, select: { id: true },
      });
      if (!target) throw new NotFoundException('Project image not found');
      await tx.projectMedia.updateMany({
        where: { projectId: id, type: 'IMAGE', isCover: true }, data: { isCover: false },
      });
      await tx.projectMedia.update({ where: { id: imageId }, data: { isCover: true } });
      return this.result(tx, id, revision);
    });
  }

  async remove(id: string, imageId: string, ownerId: string, revision: number) {
    await this.owned(id, ownerId, revision);
    const changed = await this.prisma.$transaction(async tx => {
      await this.lock(tx, id, ownerId, revision);
      const target = await tx.projectMedia.findFirst({
        where: { id: imageId, projectId: id, type: 'IMAGE' }, select: { id: true, storageKey: true, isCover: true },
      });
      if (!target?.storageKey) throw new NotFoundException('Project image not found');
      await tx.projectMedia.delete({ where: { id: imageId } });
      if (target.isCover) {
        const next = await tx.projectMedia.findFirst({
          where: { projectId: id, type: 'IMAGE' }, orderBy: order, select: { id: true },
        });
        if (next) await tx.projectMedia.update({ where: { id: next.id }, data: { isCover: true } });
      }
      return { key: target.storageKey, result: await this.result(tx, id, revision) };
    });
    await this.cleanup(id, changed.key);
    return changed.result;
  }

  private scope(id: string, actor?: Actor): Prisma.ProjectWhereInput {
    if (!actor) return { id, ...published };
    const moderator = actor.role === 'ADMIN' || actor.role === 'OWNER';
    return { id, archivedAt: null, OR: [
      { ownerId: actor.sub },
      ...(moderator ? [{ status: { in: [ProjectStatus.PENDING, ProjectStatus.APPROVED, ProjectStatus.REJECTED] } }] : []),
    ] };
  }

  async list(id: string, actor?: Actor) {
    const project = await this.prisma.project.findFirst({
      where: this.scope(id, actor),
      select: { media: { where: { type: 'IMAGE' }, orderBy: order, select } },
    });
    if (!project) throw new NotFoundException('Project not found');
    return { items: project.media.map(row => item(id, row, !!actor)) };
  }

  async image(id: string, imageId: string, actor?: Actor) {
    const row = await this.prisma.projectMedia.findFirst({
      where: { id: imageId, projectId: id, type: 'IMAGE', project: this.scope(id, actor) },
      select: { storageKey: true },
    });
    if (!row?.storageKey) throw new NotFoundException('Project image not found');
    return readProjectImage(id, row.storageKey);
  }
}
