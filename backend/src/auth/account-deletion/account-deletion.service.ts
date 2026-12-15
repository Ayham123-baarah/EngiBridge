import { ConflictException, ForbiddenException, Injectable, Logger, NotFoundException } from '@nestjs/common';
import * as argon2 from 'argon2';
import { PrismaService } from '../../prisma/prisma.service.js';
import { cancelPendingForMember } from '../../marketplace/order-reservations.js';
import { removeImages } from '../../marketplace/listing-images.js';
import { removeProjectMedia } from '../../projects/project-image-storage.js';

@Injectable()
export class AccountDeletionService {
  private readonly logger = new Logger(AccountDeletionService.name);

  constructor(private readonly prisma: PrismaService) {}

  async remove(actorId: string, targetId: string, password: string, administrative: boolean) {
    const actor = await this.prisma.user.findUnique({
      where: { id: actorId },
      select: { role: true, status: true, emailVerifiedAt: true, passwordHash: true, tokenVersion: true },
    });
    if (!actor || actor.status !== 'ACTIVE' || !actor.emailVerifiedAt) {
      throw new ForbiddenException('Account deletion is not available');
    }
    if (administrative ? actor.role !== 'OWNER' || actorId === targetId
        : actor.role === 'OWNER' || actorId !== targetId) {
      throw new ForbiddenException('Insufficient permissions to delete this account');
    }
    if (!await argon2.verify(actor.passwordHash, password)) {
      throw new ForbiddenException('Current password is incorrect');
    }

    const deleted = await this.prisma.$transaction(async tx => {
      for (const id of [...new Set([actorId, targetId])].sort()) {
        await tx.$queryRaw`SELECT "id" FROM "User" WHERE "id" = ${id}::uuid FOR UPDATE`;
      }
      const current = await tx.user.findUnique({
        where: { id: actorId },
        select: { role: true, status: true, emailVerifiedAt: true, passwordHash: true, tokenVersion: true },
      });
      if (!current || current.status !== 'ACTIVE' || !current.emailVerifiedAt ||
          current.passwordHash !== actor.passwordHash || current.tokenVersion !== actor.tokenVersion ||
          current.role !== actor.role) {
        throw new ForbiddenException('Account changed. Please sign in again');
      }
      const target = await tx.user.findUnique({ where: { id: targetId }, select: { id: true, role: true } });
      if (!target) throw new NotFoundException('User not found');
      if (target.role === 'OWNER') throw new ForbiddenException('Owner accounts cannot be deleted');

      if (await tx.marketplaceOrder.count({ where: { status: 'ACCEPTED', OR: [{ buyerId: targetId }, { sellerId: targetId }] } })) {
        throw new ConflictException('Resolve accepted orders before deleting this account');
      }
      await cancelPendingForMember(tx, targetId, actorId);
      const listings = await tx.marketplaceListing.findMany({
        where: { sellerId: targetId }, select: { id: true },
      });
      const projects = await tx.project.findMany({ where: { ownerId: targetId }, select: { id: true } });
      await tx.marketplaceListing.deleteMany({ where: { sellerId: targetId } });
      await tx.user.delete({ where: { id: targetId } });
      await tx.adminAuditEvent.create({ data: {
        actorId, actorRole: current.role, action: administrative ? 'user.deleted' : 'user.self_deleted',
        targetId, detail: 'Account and ' + listings.length + ' marketplace listings deleted',
      } });
      return { listingIds: listings.map(row => row.id), projectIds: projects.map(row => row.id) };
    }, { isolationLevel: 'ReadCommitted' });

    let cleanupPending = 0;
    for (const id of deleted.listingIds) {
      try { await removeImages(id); }
      catch {
        cleanupPending++;
        this.logger.warn('Listing image cleanup failed for deleted listing ' + id);
      }
    }
    for (const id of deleted.projectIds) {
      try { await removeProjectMedia(id); }
      catch {
        cleanupPending++;
        this.logger.warn('Project media cleanup failed for deleted project ' + id);
      }
    }
    return { deleted: true, cleanupPending };
  }
}
