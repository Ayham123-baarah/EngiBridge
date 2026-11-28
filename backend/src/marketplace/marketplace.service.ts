import {
  BadRequestException, ForbiddenException, Injectable, Logger, NotFoundException,
} from '@nestjs/common';
import { ListingStatus, Role } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { CreateListingDto } from './dto/create-listing.dto.js';
import { ReviewListingDto } from './dto/review-listing.dto.js';
import { randomUUID } from 'node:crypto';
import { IMAGE_NAME, readImage, removeImages, storeImages, type ListingImageUpload } from './listing-images.js';

function withImageUrls<T extends { id: string; imageFiles?: string[] }>(row: T, privateView: boolean) {
  const { imageFiles = [], ...rest } = row;
  const segment = privateView ? 'private-images' : 'images';
  return { ...rest, imageUrls: imageFiles.map(name =>
    '/marketplace/' + row.id + '/' + segment + '/' + name) };
}

@Injectable()
export class MarketplaceService {
  private readonly logger = new Logger(MarketplaceService.name);
  constructor(private readonly prisma: PrismaService) {}

  async approved() {
    const rows = await this.prisma.marketplaceListing.findMany({
      where: { status: ListingStatus.APPROVED },
      orderBy: { createdAt: 'desc' },
      select: {
        id: true, title: true, description: true, priceIls: true,
        quantityAvailable: true, itemCondition: true, createdAt: true, imageFiles: true, categoryId: true, subcategoryId: true,
      },
    });
    return rows.map(row => withImageUrls(row, false));
  }

  async mine(userId: string) {
    const rows = await this.prisma.marketplaceListing.findMany({
      where: { sellerId: userId },
      orderBy: { createdAt: 'desc' },
      select: {
        id: true, title: true, priceIls: true, quantityAvailable: true,
        status: true, rejectionReason: true, imageFiles: true, categoryId: true, subcategoryId: true,
      },
    });
    return rows.map(row => withImageUrls(row, true));
  }

  async create(userId: string, body: CreateListingDto, files: ListingImageUpload[] = []) {
    const title = body.title.trim();
    const description = body.description.trim();
    if (Array.from(title).length < 5 || Array.from(title).length > 120 ||
      Array.from(description).length < 10 || Array.from(description).length > 5000) {
      throw new BadRequestException('Listing title or description length invalid');
    }
    const category = await this.prisma.catalogCategory.findUnique({
      where: { id: body.categoryId }, select: { id: true },
    });
    if (!category) throw new BadRequestException('Category not found');
    if (body.subcategoryId != null) {
      const sub = await this.prisma.catalogSubcategory.findUnique({
        where: { id: body.subcategoryId }, select: { categoryId: true },
      });
      if (!sub || sub.categoryId !== category.id) {
        throw new BadRequestException('Subcategory must belong to selected category');
      }
    } else if (await this.prisma.catalogSubcategory.count({ where: { categoryId: category.id } })) {
      throw new BadRequestException('Select a subcategory');
    }
    const id = randomUUID();
    const imageFiles = files.length ? await storeImages(id, files) : [];
    try {
      const row = await this.prisma.marketplaceListing.create({
      data: {
        id, imageFiles, categoryId: category.id, subcategoryId: body.subcategoryId ?? null,
        sellerId: userId,
        title,
        description,
        priceIls: body.priceIls,
        quantityAvailable: body.quantityAvailable,
        itemCondition: body.itemCondition,
        status: ListingStatus.PENDING,
      },
      select: {
        id: true, title: true, priceIls: true, quantityAvailable: true,
        status: true, rejectionReason: true, imageFiles: true, categoryId: true, subcategoryId: true,
      },
      });
      return withImageUrls(row, true);
    } catch (error) {
      if (imageFiles.length) {
        try { await removeImages(id); }
        catch { this.logger.error('Could not clean images for listing ' + id); }
      }
      throw error;
    }
  }

  async image(id: string, name: string, viewer?: { sub: string; role: string }) {
    if (!IMAGE_NAME.test(name)) throw new NotFoundException('Image not found');
    const row = await this.prisma.marketplaceListing.findUnique({
      where: { id }, select: { sellerId: true, status: true, imageFiles: true },
    });
    if (!row || !row.imageFiles.includes(name)) throw new NotFoundException('Image not found');
    const allowed = viewer
      ? viewer.sub === row.sellerId || viewer.role === Role.ADMIN || viewer.role === Role.OWNER
      : row.status === ListingStatus.APPROVED;
    if (!allowed) throw new NotFoundException('Image not found');
    return readImage(id, name);
  }

  requireModerator(role: string) {
    if (role !== Role.OWNER && role !== Role.ADMIN) {
      throw new ForbiddenException('Only admins can review listings');
    }
  }

  async pending() {
    const rows = await this.prisma.marketplaceListing.findMany({
      where: { status: ListingStatus.PENDING },
      orderBy: { createdAt: 'asc' },
      select: {
        id: true, title: true, description: true,
        priceIls: true, quantityAvailable: true, itemCondition: true,
        sellerId: true, createdAt: true, imageFiles: true, categoryId: true, subcategoryId: true,
      },
    });
    return rows.map(row => withImageUrls(row, true));
  }

  async review(id: string, body: ReviewListingDto) {
    if (body.status !== ListingStatus.APPROVED && body.status !== ListingStatus.REJECTED) {
      throw new BadRequestException('Review must approve or reject');
    }
    const reason = body.rejectionReason?.trim() || null;
    if (body.status === ListingStatus.REJECTED && !reason) {
      throw new BadRequestException('Rejection reason is required');
    }
    const existing = await this.prisma.marketplaceListing.findUnique({
      where: { id }, select: { id: true, status: true },
    });
    if (!existing) throw new NotFoundException('Listing not found');
    if (existing.status !== ListingStatus.PENDING) {
      throw new BadRequestException('Listing has already been reviewed');
    }
    // Concurrency safety: approve only a pending row.
    const updated = await this.prisma.marketplaceListing.updateMany({
      where: { id, status: ListingStatus.PENDING },
      data: { status: body.status, rejectionReason: reason },
    });
    if (updated.count !== 1) throw new BadRequestException('Listing already reviewed');
    return this.prisma.marketplaceListing.findUnique({ where: { id } });
  }
}
