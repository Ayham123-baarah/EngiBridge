import {
  BadRequestException, ConflictException, Injectable, NotFoundException,
} from '@nestjs/common';
import { Prisma, ProjectStatus } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import type { ReplaceProjectComponentsDto } from './dto/project-components.dto.js';

const listingAvailable = {
  status: 'APPROVED', availability: 'AVAILABLE', seller: { status: 'ACTIVE' },
} satisfies Prisma.MarketplaceListingWhereInput;

const componentSelect = {
  id: true, componentName: true, quantity: true, notes: true, sortOrder: true,
  catalogComponent: { select: { id: true, name: true } },
  marketplaceListing: { select: {
    id: true, title: true, status: true, availability: true,
    seller: { select: { status: true } },
  } },
} satisfies Prisma.ProjectComponentSelect;

type ComponentRow = Prisma.ProjectComponentGetPayload<{ select: typeof componentSelect }>;

function visibleComponent(row: ComponentRow) {
  const listing = row.marketplaceListing;
  const available = listing?.status === 'APPROVED' && listing.availability === 'AVAILABLE' &&
    listing.seller.status === 'ACTIVE';
  return {
    id: row.id, componentName: row.componentName, quantity: row.quantity,
    notes: row.notes, sortOrder: row.sortOrder,
    catalogComponentId: row.catalogComponent?.id ?? null,
    marketplaceListingId: available ? listing.id : null,
  };
}

@Injectable()
export class ProjectComponentsService {
  constructor(private readonly prisma: PrismaService) {}

  private async read(where: Prisma.ProjectWhereInput) {
    const project = await this.prisma.project.findFirst({
      where, select: {
        components: { orderBy: [{ sortOrder: 'asc' }, { id: 'asc' }], select: componentSelect },
      },
    });
    if (!project) throw new NotFoundException('Project not found');
    return { items: project.components.map(visibleComponent) };
  }

  publicComponents(id: string) {
    return this.read({
      id, status: ProjectStatus.APPROVED, archivedAt: null, publishedAt: { not: null },
      owner: { status: 'ACTIVE', emailVerifiedAt: { not: null } },
    });
  }

  mine(id: string, ownerId: string) {
    return this.read({ id, ownerId, archivedAt: null });
  }

  async replace(id: string, ownerId: string, body: ReplaceProjectComponentsDto) {
    return this.prisma.$transaction(async tx => {
      const project = await tx.project.findFirst({
        where: { id, ownerId, archivedAt: null },
        select: { revision: true },
      });
      if (!project) throw new NotFoundException('Project not found');
      if (project.revision !== body.revision) throw new ConflictException('Project changed; refresh and retry');

      // Acquire the parent row lock before touching any child rows. All project
      // content mutations use the same revision predicate and invalidate approval.
      const locked = await tx.project.updateMany({
        where: { id, ownerId, archivedAt: null, revision: body.revision },
        data: {
          status: ProjectStatus.DRAFT, publishedAt: null, rejectionReason: null,
          revision: { increment: 1 },
        },
      });
      if (locked.count !== 1) throw new ConflictException('Project changed; refresh and retry');

      const catalogIds = [...new Set(body.components.flatMap(c => c.catalogComponentId ? [c.catalogComponentId] : []))];
      const listingIds = [...new Set(body.components.flatMap(c => c.marketplaceListingId ? [c.marketplaceListingId] : []))];
      const [catalog, listings] = await Promise.all([
        catalogIds.length ? tx.catalogComponent.findMany({
          where: { id: { in: catalogIds } }, select: { id: true, name: true },
        }) : [],
        listingIds.length ? tx.marketplaceListing.findMany({
          where: { id: { in: listingIds }, ...listingAvailable }, select: { id: true, title: true },
        }) : [],
      ]);
      const catalogNames = new Map(catalog.map(c => [c.id, c.name]));
      const listingNames = new Map(listings.map(c => [c.id, c.title]));
      const rows = body.components.map((c, sortOrder) => {
        if (c.catalogComponentId !== undefined && c.marketplaceListingId !== undefined) {
          throw new BadRequestException('Choose one component source per row');
        }
        let name = c.componentName?.trim() ?? '';
        if (c.catalogComponentId !== undefined) {
          const found = catalogNames.get(c.catalogComponentId);
          if (found === undefined) throw new BadRequestException('Catalog component not found');
          name = found.trim();
        }
        if (c.marketplaceListingId !== undefined) {
          const found = listingNames.get(c.marketplaceListingId);
          if (found === undefined) throw new BadRequestException('Marketplace listing is unavailable');
          name = found.trim();
        }
        if (!name || name.length > 160) throw new BadRequestException('Component name must contain 1 to 160 characters');
        return {
          projectId: id, componentName: name, quantity: c.quantity,
          notes: c.notes?.trim() ?? '', sortOrder,
          catalogComponentId: c.catalogComponentId ?? null,
          marketplaceListingId: c.marketplaceListingId ?? null,
        };
      });

      // Validation happens before replacement, and any failure rolls back the
      // parent revision change and the entire replacement.
      await tx.projectComponent.deleteMany({ where: { projectId: id } });
      if (rows.length) await tx.projectComponent.createMany({ data: rows });
      const items = await tx.projectComponent.findMany({
        where: { projectId: id }, orderBy: [{ sortOrder: 'asc' }, { id: 'asc' }], select: componentSelect,
      });
      return { id, status: ProjectStatus.DRAFT, revision: body.revision + 1, items: items.map(visibleComponent) };
    });
  }
}
