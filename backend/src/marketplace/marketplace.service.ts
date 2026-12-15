import {
  BadRequestException, ConflictException, ForbiddenException, Inject, Injectable, Logger, NotFoundException,
} from '@nestjs/common';
import { ListingAvailability, ListingStatus, Role } from '../generated/prisma/client.js';
import type { Prisma } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { CreateListingDto } from './dto/create-listing.dto.js';
import { EditListingDto } from './dto/edit-listing.dto.js';
import { reportHiddenListingReason } from './listing-moderation-policy.js';
import { ReviewListingDto } from './dto/review-listing.dto.js';
import { randomUUID } from 'node:crypto';
import { memberPhotoSelect, presentMember } from '../auth/member-identity.js';
import { IMAGE_NAME, MAX_IMAGES, appendImages, readImage, removeImageFiles, removeImages, storeImages, type ListingImageUpload } from './listing-images.js';

function withImageUrls<T extends { id: string; imageFiles?: string[] }>(row: T, privateView: boolean) {
  const { imageFiles = [], ...rest } = row;
  const segment = privateView ? 'private-images' : 'images';
  return { ...rest, imageUrls: imageFiles.map(name =>
    '/marketplace/' + row.id + '/' + segment + '/' + name) };
}

@Injectable()
export class MarketplaceService {
  private readonly logger = new Logger(MarketplaceService.name);
  constructor(@Inject(PrismaService) private readonly prisma: Prisma.TransactionClient) {}

  async approved() {
    const rows = await this.prisma.marketplaceListing.findMany({
      where: { status: ListingStatus.APPROVED, availability: ListingAvailability.AVAILABLE,
        quantityAvailable:{gt:0},seller:{status:'ACTIVE',emailVerifiedAt:{not:null}} },
      orderBy: { createdAt: 'desc' },
      select: {
        id: true, title: true, description: true, priceIls: true,
        quantityAvailable: true, itemCondition: true, createdAt: true, imageFiles: true, categoryId: true, subcategoryId: true, specifications: true,
        seller: { select: memberPhotoSelect },
      },
    });
    return rows.map(({ seller, ...row }) => withImageUrls({ ...row, seller: presentMember(seller) }, false));
  }

  async sellerContact(id: string, viewerId: string) {
    const row = await this.prisma.marketplaceListing.findFirst({
      where: { id, status: ListingStatus.APPROVED, availability: ListingAvailability.AVAILABLE,
        seller: { status: 'ACTIVE' } },
      select: { sellerId: true, seller: { select: { name: true, whatsappNumber: true, shareWhatsapp: true } } },
    });
    if (!row) throw new NotFoundException('Listing not available');
    return { sellerName: row.seller.name, isOwnListing: row.sellerId === viewerId,
      whatsappNumber: row.sellerId !== viewerId && row.seller.shareWhatsapp ? row.seller.whatsappNumber : null };
  }

  async mine(userId: string) {
    const rows = await this.prisma.marketplaceListing.findMany({
      where: { sellerId: userId, availability: { not: ListingAvailability.ARCHIVED } },
      orderBy: { createdAt: 'desc' },
      select: {
        id: true, title: true, description: true, priceIls: true, quantityAvailable: true,
        itemCondition: true, status: true, availability: true, revision: true,
        createdAt: true, updatedAt: true, rejectionReason: true, imageFiles: true, categoryId: true, subcategoryId: true, specifications: true,
      },
    });
    return rows.map(row => withImageUrls(row, true));
  }

  private async validatedDetails(body: CreateListingDto) {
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
    return {
      title, description, categoryId: category.id, subcategoryId: body.subcategoryId ?? null,
      priceIls: body.priceIls, quantityAvailable: body.quantityAvailable, itemCondition: body.itemCondition,
    };
  }

  async create(userId: string, body: CreateListingDto, files: ListingImageUpload[] = []) {
    const details = await this.validatedDetails(body);
    if (!files.length || files.length > MAX_IMAGES) throw new BadRequestException('Choose 1 to 5 images');
    const id = randomUUID();
    const imageFiles = files.length ? await storeImages(id, files) : [];
    try {
      const row = await this.prisma.marketplaceListing.create({
      data: {
        id, imageFiles, sellerId: userId, ...details,
        specifications: (body.specifications ?? []).map(s => s.trim()),
        status: ListingStatus.PENDING,
      },
      select: {
        id: true, title: true, description: true, priceIls: true, quantityAvailable: true,
        itemCondition: true, status: true, availability: true, revision: true,
        createdAt: true, updatedAt: true, rejectionReason: true, imageFiles: true, categoryId: true, subcategoryId: true, specifications: true,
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

  private async ownedAvailable(id: string, userId: string, revision: number) {
    const row = await this.prisma.marketplaceListing.findUnique({ where: { id } });
    if (!row || row.sellerId !== userId || row.availability === ListingAvailability.ARCHIVED) {
      throw new NotFoundException('Listing not found');
    }
    if (row.revision !== revision) throw new ConflictException('Listing changed; refresh and retry');
    return row;
  }

  async edit(id: string, userId: string, body: EditListingDto, files: ListingImageUpload[] = []) {
    const row = await this.ownedAvailable(id, userId, body.revision);
    if (row.availability !== ListingAvailability.AVAILABLE) {
      throw new ConflictException('Only available listings can be edited');
    }
    const details = await this.validatedDetails(body);
    const retained = body.retainImageFiles ?? row.imageFiles;
    if (retained.some(name => !row.imageFiles.includes(name)) ||
        new Set(retained).size !== retained.length || retained.length + files.length > MAX_IMAGES) {
      throw new BadRequestException('Invalid retained photos or too many images');
    }
    const count = retained.length + files.length;
    if (count < 1) throw new BadRequestException('At least one photo is required');
    const order = body.photoOrder ?? Array.from({ length: count }, (_, i) => i);
    if (order.length !== count || new Set(order).size !== count ||
        order.some(i => !Number.isInteger(i) || i < 0 || i >= count)) {
      throw new BadRequestException('Invalid photo order');
    }
    const added = await appendImages(id, files);
    const combined = [...retained, ...added];
    let result;
    try {
      result = await this.prisma.marketplaceListing.updateMany({
        where: { id, sellerId: userId, revision: body.revision, availability: ListingAvailability.AVAILABLE, orders: { none: { status: { in: ['PENDING', 'ACCEPTED'] } } } },
        data: { ...details, imageFiles: order.map(i => combined[i]),
          ...(Array.isArray(body.specifications) && { specifications: body.specifications.map(s => s.trim()) }),
          status: ListingStatus.PENDING,
          rejectionReason: null, revision: { increment: 1 } },
      });
    } catch (error) {
      await this.cleanupFiles(id, added);
      throw error;
    }
    if (result.count !== 1) {
      await this.cleanupFiles(id, added);
      throw new ConflictException('Listing changed; refresh and retry');
    }
    await this.cleanupFiles(id, row.imageFiles.filter(name => !retained.includes(name)));
    return { id, revision: body.revision + 1, status: ListingStatus.PENDING };
  }

  private async cleanupFiles(id: string, names: string[]) {
    try { await removeImageFiles(id, names); }
    catch { this.logger.error('Could not clean replaced photos for listing ' + id); }
  }

  async updateStock(id: string, userId: string, revision: number, quantity: number) {
    if (!Number.isInteger(quantity) || quantity < 0 || quantity > 10000) {
      throw new BadRequestException('Invalid stock quantity');
    }
    const row = await this.ownedAvailable(id,userId,revision);
    if (row.status !== ListingStatus.APPROVED) {
      throw new ConflictException('Only approved listings can update stock');
    }
    if (row.availability === ListingAvailability.SOLD && quantity === 0) {
      throw new BadRequestException('Enter a positive quantity to restock');
    }
    const availability = quantity === 0 ? ListingAvailability.SOLD : ListingAvailability.AVAILABLE;
    // An already approved listing can change stock without changing reviewed content.
    const result = await this.prisma.marketplaceListing.updateMany({
      where:{id,sellerId:userId,revision,status:ListingStatus.APPROVED,availability:row.availability, orders: { none: { status: { in: ['PENDING', 'ACCEPTED'] } } }},
      data:{quantityAvailable:quantity,availability,revision:{increment:1}},
    });
    if (result.count !== 1) throw new ConflictException('Listing changed; refresh and retry');
    return {id,revision:revision+1,availability,quantityAvailable:quantity};
  }

  async markSold(id: string, userId: string, revision: number) {
    const row = await this.ownedAvailable(id, userId, revision);
    if (row.availability !== ListingAvailability.AVAILABLE || row.status !== ListingStatus.APPROVED) {
      throw new ConflictException('Only published available listings can be marked sold');
    }
    const result = await this.prisma.marketplaceListing.updateMany({
      where: { id, sellerId: userId, revision, availability: ListingAvailability.AVAILABLE,
        status: ListingStatus.APPROVED, orders: { none: { status: { in: ['PENDING', 'ACCEPTED'] } } } },
      data: { availability: ListingAvailability.SOLD, quantityAvailable: 0, revision: { increment: 1 } },
    });
    if (result.count !== 1) throw new ConflictException('Listing changed; refresh and retry');
    return { id, revision: revision + 1, availability: ListingAvailability.SOLD };
  }

  async archive(id: string, userId: string, revision: number) {
    const row = await this.ownedAvailable(id, userId, revision);
    const result = await this.prisma.marketplaceListing.updateMany({
      where: { id, sellerId: userId, revision, availability: row.availability, orders: { none: { status: { in: ['PENDING', 'ACCEPTED'] } } } },
      data: { availability: ListingAvailability.ARCHIVED, revision: { increment: 1 } },
    });
    if (result.count !== 1) throw new ConflictException('Listing changed; refresh and retry');
    return { id, revision: revision + 1, availability: ListingAvailability.ARCHIVED };
  }

  async image(id: string, name: string, viewer?: { sub: string; role: string }) {
    if (!IMAGE_NAME.test(name)) throw new NotFoundException('Image not found');
    const row = await this.prisma.marketplaceListing.findUnique({
      where: { id }, select: { sellerId: true, status: true, availability: true, imageFiles: true },
    });
    if (!row || row.availability === ListingAvailability.ARCHIVED || !row.imageFiles.includes(name)) throw new NotFoundException('Image not found');
    const allowed = viewer
      ? viewer.sub === row.sellerId || viewer.role === Role.ADMIN || viewer.role === Role.OWNER
      : row.status === ListingStatus.APPROVED && row.availability === ListingAvailability.AVAILABLE;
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
      where: { status: ListingStatus.PENDING, availability: ListingAvailability.AVAILABLE },
      orderBy: { createdAt: 'asc' },
      select: {
        id: true, title: true, description: true,
        priceIls: true, quantityAvailable: true, itemCondition: true,
        sellerId: true, createdAt: true, updatedAt: true, revision: true, imageFiles: true, categoryId: true, subcategoryId: true, specifications: true,
        seller: { select: { id: true, name: true } },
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
    if (body.status === ListingStatus.REJECTED && reason === reportHiddenListingReason) {
      throw new BadRequestException('This rejection reason is reserved for report moderation');
    }
    const existing = await this.prisma.marketplaceListing.findUnique({
      where: { id }, select: { id: true, status: true, availability: true, revision: true },
    });
    if (!existing) throw new NotFoundException('Listing not found');
    if (existing.availability !== ListingAvailability.AVAILABLE || existing.status !== ListingStatus.PENDING) {
      throw new BadRequestException('Listing has already been reviewed');
    }
    if (existing.revision !== body.revision) throw new ConflictException('Listing changed; refresh and review again');
    // Concurrency safety: approve only the exact version reviewed.
    const updated = await this.prisma.marketplaceListing.updateMany({
      where: { id, status: ListingStatus.PENDING, availability: ListingAvailability.AVAILABLE, revision: body.revision },
      data: { status: body.status, rejectionReason: body.status === ListingStatus.REJECTED ? reason : null, revision: { increment: 1 } },
    });
    if (updated.count !== 1) throw new ConflictException('Listing changed; refresh and review again');
    return this.prisma.marketplaceListing.findUnique({ where: { id } });
  }
}
