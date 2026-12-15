import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';
import { memberPhotoSelect, presentMember } from '../auth/member-identity.js';
import type { CreateMarketplaceOrderDto } from './dto/marketplace-order.dto.js';
import { releaseOrderStock } from './order-reservations.js';
import { nextOrderStatus, releasesStock, type OrderAction } from './order-policy.js';

@Injectable()
export class MarketplaceOrdersService {
  constructor(private readonly prisma: PrismaService) {}

  async create(buyerId: string, body: CreateMarketplaceOrderDto) {
    if (!Number.isInteger(body.quantity) || body.quantity < 1 || body.quantity > 10000) {
      throw new BadRequestException('Invalid order quantity');
    }
    return this.prisma.$transaction(async tx => {
      const existing = await tx.marketplaceOrder.findUnique({ where: { id: body.requestId } });
      if (existing) {
        if (existing.buyerId === buyerId && existing.listingId === body.listingId &&
            existing.quantity === body.quantity && existing.unitPriceIls.equals(body.expectedUnitPriceIls)) return existing;
        throw new ConflictException('Order request ID already used');
      }
      const listing = await tx.marketplaceListing.findFirst({
        where: { id: body.listingId, status: 'APPROVED', availability: 'AVAILABLE',
          seller: { status: 'ACTIVE', emailVerifiedAt: { not: null } } },
        select: { id: true, sellerId: true, title: true, quantityAvailable: true, priceIls: true, revision: true },
      });
      if (!listing) throw new NotFoundException('Listing not available');
      if (listing.sellerId === buyerId) throw new BadRequestException('You cannot buy your own listing');
      for (const id of [buyerId, listing.sellerId].sort()) {
        const member = await tx.$queryRaw<{ id: string }[]>`SELECT id FROM "User"
          WHERE id = ${id}::uuid AND status = 'ACTIVE' AND "emailVerifiedAt" IS NOT NULL FOR NO KEY UPDATE`;
        if (!member.length) throw new ConflictException('Account is no longer available');
      }
      if (!listing.priceIls.equals(body.expectedUnitPriceIls)) throw new ConflictException('Price changed; refresh the listing');
      if (listing.quantityAvailable < body.quantity) throw new ConflictException('Not enough stock');
      const stock = await tx.marketplaceListing.updateMany({
        where: { id: listing.id, revision: listing.revision, status: 'APPROVED', availability: 'AVAILABLE',
          quantityAvailable: { gte: body.quantity }, seller: { status: 'ACTIVE', emailVerifiedAt: { not: null } } },
        data: { quantityAvailable: { decrement: body.quantity }, revision: { increment: 1 },
          availability: listing.quantityAvailable === body.quantity ? 'SOLD' : 'AVAILABLE' },
      });
      if (stock.count !== 1) throw new ConflictException('Listing changed; refresh and retry');
      return tx.marketplaceOrder.create({
        data: { id: body.requestId, listingId: listing.id, buyerId, sellerId: listing.sellerId,
          title: listing.title, quantity: body.quantity, unitPriceIls: listing.priceIls,
          totalPriceIls: listing.priceIls.mul(body.quantity), lastActorId: buyerId },
      });
    });
  }

  async list(userId: string, sales: boolean) {
    const rows = await this.prisma.marketplaceOrder.findMany({
      where: sales ? { sellerId: userId } : { buyerId: userId },
      orderBy: { createdAt: 'desc' },
      include: {
        buyer: { select: memberPhotoSelect }, seller: { select: memberPhotoSelect },
        listing: { select: { status: true, availability: true, imageFiles: true,
          seller: { select: { status: true, emailVerifiedAt: true } } } },
      },
    });
    return rows.map(({ buyer, seller, listing, ...order }) => ({
      ...order, buyer: buyer ? presentMember(buyer) : null, seller: seller ? presentMember(seller) : null,
      // Only expose a thumbnail while the listing is publicly available.
      thumbnailPath: listing?.status === 'APPROVED' && listing.availability === 'AVAILABLE' &&
        listing.seller.status === 'ACTIVE' && listing.seller.emailVerifiedAt && listing.imageFiles[0]
        ? '/marketplace/' + order.listingId + '/images/' + listing.imageFiles[0] : null,
    }));
  }

  async update(userId: string, id: string, action: OrderAction) {
    return this.prisma.$transaction(async tx => {
      let order = await tx.marketplaceOrder.findFirst({
        where: { id, OR: [{ buyerId: userId }, { sellerId: userId }] },
      });
      if (!order) throw new NotFoundException('Order not found');
      for (const memberId of [order.buyerId, order.sellerId].filter((value): value is string => value !== null).sort()) {
        const members = await tx.$queryRaw<{ status: string }[]>`SELECT status::text FROM "User" WHERE id = ${memberId}::uuid FOR NO KEY UPDATE`;
        if ((memberId === userId || action === 'ACCEPT') && members[0]?.status !== 'ACTIVE') {
          throw new ConflictException('Account is no longer available');
        }
      }
      order = await tx.marketplaceOrder.findFirst({ where: { id, OR: [{ buyerId: userId }, { sellerId: userId }] } });
      if (!order) throw new NotFoundException('Order not found');
      const status = nextOrderStatus(order.status, action, order.buyerId === userId);
      const changed = await tx.marketplaceOrder.updateMany({
        where: { id, status: order.status }, data: { status, lastActorId: userId },
      });
      if (changed.count !== 1) throw new ConflictException('Order changed; refresh and retry');
      if (releasesStock(status)) await releaseOrderStock(tx, order);
      return tx.marketplaceOrder.findUniqueOrThrow({ where: { id } });
    });
  }
}
