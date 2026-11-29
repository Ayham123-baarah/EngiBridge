import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';

@Injectable()
export class FavoritesService {
  constructor(private readonly prisma: PrismaService) {}

  async mine(userId: string) {
    const [catalog, listings] = await Promise.all([
      this.prisma.catalogFavorite.findMany({
        where: { userId }, select: { componentId: true, createdAt: true },
      }),
      this.prisma.listingFavorite.findMany({
        where: { userId }, select: { listingId: true, createdAt: true },
      }),
    ]);
    return [
      ...catalog.map(row => ({ kind: 'catalog', id: row.componentId, createdAt: row.createdAt })),
      ...listings.map(row => ({ kind: 'listing', id: row.listingId, createdAt: row.createdAt })),
    ].sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime());
  }

  async set(userId: string, kind: 'catalog' | 'listing', id: string, saved: boolean) {
    if (kind === 'listing') {
      if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id)) {
        throw new BadRequestException('Invalid listing ID');
      }
      if (saved) {
        const item = await this.prisma.marketplaceListing.findFirst({
          where: { id, status: 'APPROVED', availability: 'AVAILABLE' },
          select: { id: true },
        });
        if (!item) throw new NotFoundException('Listing not available');
        await this.prisma.listingFavorite.createMany({
          data: { userId, listingId: id }, skipDuplicates: true,
        });
      } else {
        await this.prisma.listingFavorite.deleteMany({ where: { userId, listingId: id } });
      }
    } else {
      if (saved) {
        const item = await this.prisma.catalogComponent.findUnique({
          where: { id }, select: { id: true },
        });
        if (!item) throw new NotFoundException('Component not found');
        await this.prisma.catalogFavorite.createMany({
          data: { userId, componentId: id }, skipDuplicates: true,
        });
      } else {
        await this.prisma.catalogFavorite.deleteMany({ where: { userId, componentId: id } });
      }
    }
    return { kind, id, saved };
  }
}
