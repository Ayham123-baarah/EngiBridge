import {
  BadRequestException, ForbiddenException, Injectable, NotFoundException,
} from '@nestjs/common';
import { ListingStatus, Role } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { CreateListingDto } from './dto/create-listing.dto.js';
import { ReviewListingDto } from './dto/review-listing.dto.js';

@Injectable()
export class MarketplaceService {
  constructor(private readonly prisma: PrismaService) {}

  async approved() {
    return this.prisma.marketplaceListing.findMany({
      where: { status: ListingStatus.APPROVED },
      orderBy: { createdAt: 'desc' },
      select: {
        id: true, title: true, description: true, priceIls: true,
        quantityAvailable: true, itemCondition: true, createdAt: true,
      },
    });
  }

  async mine(userId: string) {
    return this.prisma.marketplaceListing.findMany({
      where: { sellerId: userId },
      orderBy: { createdAt: 'desc' },
      select: {
        id: true, title: true, priceIls: true, quantityAvailable: true,
        status: true, rejectionReason: true,
      },
    });
  }

  async create(userId: string, body: CreateListingDto) {
    const title = body.title.trim();
    const description = body.description.trim();
    if (Array.from(title).length < 5 || Array.from(title).length > 120 ||
      Array.from(description).length < 10 || Array.from(description).length > 5000) {
      throw new BadRequestException('Listing title or description length invalid');
    }
    return this.prisma.marketplaceListing.create({
      data: {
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
        status: true, rejectionReason: true,
      },
    });
  }

  requireModerator(role: string) {
    if (role !== Role.OWNER && role !== Role.ADMIN) {
      throw new ForbiddenException('Only admins can review listings');
    }
  }

  async pending() {
    return this.prisma.marketplaceListing.findMany({
      where: { status: ListingStatus.PENDING },
      orderBy: { createdAt: 'asc' },
      select: {
        id: true, title: true, description: true,
        priceIls: true, quantityAvailable: true, itemCondition: true,
        sellerId: true, createdAt: true,
      },
    });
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
