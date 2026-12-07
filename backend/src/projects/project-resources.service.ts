import { BadRequestException, ConflictException, Injectable, Logger, NotFoundException } from '@nestjs/common';
import { Prisma, ProjectStatus } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import type { AddResourceLinkDto, UploadPdfDto } from './dto/project-resources.dto.js';
import { safeProjectUrl, youtubeUrl } from './project-resource-links.js';
import { openProjectFile, removeProjectFile, storeProjectFile } from './project-resource-storage.js';

type Actor = { sub: string; role: string };
type Kind = 'videos' | 'resources';
const maxVideos = 2;
const maxResources = 10;
const published: Prisma.ProjectWhereInput = {
  status: ProjectStatus.APPROVED, archivedAt: null, publishedAt: { not: null },
  owner: { status: 'ACTIVE', emailVerifiedAt: { not: null } },
};
const videoSelect = { id: true, type: true, externalUrl: true, sortOrder: true } satisfies Prisma.ProjectMediaSelect;
const resourceSelect = { id: true, type: true, title: true, externalUrl: true } satisfies Prisma.ProjectResourceSelect;
function videoItem(id: string, row: Prisma.ProjectMediaGetPayload<{select: typeof videoSelect}>, privateRead: boolean) {
  return { ...row, url: row.externalUrl ?? '/projects/' + id + '/' + (privateRead ? 'private-videos' : 'videos') + '/' + row.id };
}
function resourceItem(id: string, row: Prisma.ProjectResourceGetPayload<{select: typeof resourceSelect}>, privateRead: boolean) {
  return { ...row, url: row.externalUrl ?? '/projects/' + id + '/' + (privateRead ? 'private-resources' : 'resources') + '/' + row.id };
}

@Injectable()
export class ProjectResourcesService {
  private readonly logger = new Logger(ProjectResourcesService.name);
  constructor(private readonly prisma: PrismaService) {}

  private scope(id: string, actor?: Actor): Prisma.ProjectWhereInput {
    if (!actor) return { id, ...published };
    return { id, archivedAt: null, OR: [
      { ownerId: actor.sub },
      ...(['ADMIN', 'OWNER'].includes(actor.role) ? [{ status: { in: [ProjectStatus.PENDING, ProjectStatus.APPROVED, ProjectStatus.REJECTED] } }] : []),
    ] };
  }

  async list(id: string, actor?: Actor) {
    const project = await this.prisma.project.findFirst({
      where: this.scope(id, actor),
      select: {
        media: { where: { type: { in: ['VIDEO', 'YOUTUBE'] } }, orderBy: [{ sortOrder: 'asc' }, { id: 'asc' }], select: videoSelect },
        resources: { orderBy: [{ createdAt: 'asc' }, { id: 'asc' }], select: resourceSelect },
      },
    });
    if (!project) throw new NotFoundException('Project not found');
    return { videos: project.media.map(row => videoItem(id, row, !!actor)),
      resources: project.resources.map(row => resourceItem(id, row, !!actor)) };
  }

  private async owned(id: string, ownerId: string, revision: number) {
    const row = await this.prisma.project.findFirst({
      where: { id, ownerId, archivedAt: null }, select: { revision: true },
    });
    if (!row) throw new NotFoundException('Project not found');
    if (row.revision !== revision) throw new ConflictException('Project changed; refresh and retry');
  }

  private async lock(tx: Prisma.TransactionClient, id: string, ownerId: string, revision: number) {
    const result = await tx.project.updateMany({
      where: { id, ownerId, archivedAt: null, revision },
      data: { status: ProjectStatus.DRAFT, rejectionReason: null, publishedAt: null, revision: { increment: 1 } },
    });
    if (result.count !== 1) throw new ConflictException('Project changed; refresh and retry');
  }

  private result(id: string, revision: number) {
    return { id, status: ProjectStatus.DRAFT, revision: revision + 1 };
  }

  private async cleanup(id: string, key: string) {
    try { await removeProjectFile(id, key); }
    catch { this.logger.warn('Project file cleanup failed for ' + id); }
  }

  private async checkLimit(tx: Prisma.TransactionClient, id: string, kind: Kind) {
    const count = kind === 'videos'
      ? await tx.projectMedia.count({ where: { projectId: id, type: { in: ['VIDEO', 'YOUTUBE'] } } })
      : await tx.projectResource.count({ where: { projectId: id } });
    if (count >= (kind === 'videos' ? maxVideos : maxResources)) {
      throw new BadRequestException(kind === 'videos' ? 'Choose up to 2 project videos' : 'Choose up to 10 project resources');
    }
    return count;
  }

  async addYouTube(id: string, ownerId: string, revision: number, raw: string) {
    await this.owned(id, ownerId, revision);
    const url = youtubeUrl(raw);
    return this.prisma.$transaction(async tx => {
      await this.lock(tx, id, ownerId, revision);
      const count = await this.checkLimit(tx, id, 'videos');
      const row = await tx.projectMedia.create({
        data: { projectId: id, type: 'YOUTUBE', externalUrl: url, sortOrder: count }, select: videoSelect,
      });
      return { ...this.result(id, revision), item: videoItem(id, row, true) };
    });
  }

  async addLink(id: string, ownerId: string, body: AddResourceLinkDto) {
    await this.owned(id, ownerId, body.revision);
    const url = safeProjectUrl(body.url);
    const title = body.title.trim();
    if (!title) throw new BadRequestException('Resource title is required');
    return this.prisma.$transaction(async tx => {
      await this.lock(tx, id, ownerId, body.revision);
      await this.checkLimit(tx, id, 'resources');
      const row = await tx.projectResource.create({
        data: { projectId: id, type: body.type, title, externalUrl: url }, select: resourceSelect,
      });
      return { ...this.result(id, body.revision), item: resourceItem(id, row, true) };
    });
  }

  async addVideo(id: string, ownerId: string, revision: number, bytes: Buffer) {
    await this.owned(id, ownerId, revision);
    await this.checkLimit(this.prisma, id, 'videos');
    const key = await storeProjectFile(id, 'VIDEO', bytes);
    try {
      return await this.prisma.$transaction(async tx => {
        await this.lock(tx, id, ownerId, revision);
        const count = await this.checkLimit(tx, id, 'videos');
        const row = await tx.projectMedia.create({
          data: { projectId: id, type: 'VIDEO', storageKey: key, sortOrder: count }, select: videoSelect,
        });
        return { ...this.result(id, revision), item: videoItem(id, row, true) };
      });
    } catch (error) { await this.cleanup(id, key); throw error; }
  }

  async addPdf(id: string, ownerId: string, body: UploadPdfDto, bytes: Buffer) {
    await this.owned(id, ownerId, body.revision);
    const title = body.title.trim();
    if (!title) throw new BadRequestException('Resource title is required');
    await this.checkLimit(this.prisma, id, 'resources');
    const key = await storeProjectFile(id, 'PDF', bytes);
    try {
      return await this.prisma.$transaction(async tx => {
        await this.lock(tx, id, ownerId, body.revision);
        await this.checkLimit(tx, id, 'resources');
        const row = await tx.projectResource.create({
          data: { projectId: id, type: body.type, title, storageKey: key }, select: resourceSelect,
        });
        return { ...this.result(id, body.revision), item: resourceItem(id, row, true) };
      });
    } catch (error) { await this.cleanup(id, key); throw error; }
  }

  async remove(id: string, itemId: string, ownerId: string, revision: number, kind: Kind) {
    await this.owned(id, ownerId, revision);
    const key = await this.prisma.$transaction(async tx => {
      await this.lock(tx, id, ownerId, revision);
      if (kind === 'videos') {
        const row = await tx.projectMedia.findFirst({ where: { id: itemId, projectId: id, type: { in: ['VIDEO', 'YOUTUBE'] } }, select: { storageKey: true } });
        if (!row) throw new NotFoundException('Project video not found');
        await tx.projectMedia.delete({ where: { id: itemId } });
        return row.storageKey;
      }
      const row = await tx.projectResource.findFirst({ where: { id: itemId, projectId: id }, select: { storageKey: true } });
      if (!row) throw new NotFoundException('Project resource not found');
      await tx.projectResource.delete({ where: { id: itemId } });
      return row.storageKey;
    });
    if (key) await this.cleanup(id, key);
    return this.result(id, revision);
  }

  async file(id: string, itemId: string, kind: Kind, actor?: Actor) {
    const row = kind === 'videos'
      ? await this.prisma.projectMedia.findFirst({ where: { id: itemId, projectId: id, type: 'VIDEO', project: this.scope(id, actor) }, select: { storageKey: true } })
      : await this.prisma.projectResource.findFirst({ where: { id: itemId, projectId: id, project: this.scope(id, actor) }, select: { storageKey: true } });
    if (!row?.storageKey) throw new NotFoundException('Project file not found');
    return openProjectFile(id, row.storageKey, kind === 'videos' ? 'VIDEO' : 'PDF');
  }
}
