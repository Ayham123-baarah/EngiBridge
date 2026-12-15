import { ConflictException } from '@nestjs/common';
import type { Prisma } from '../generated/prisma/client.js';

type Reservation = { id: string; listingId: string | null; quantity: number; status: string };
export async function releaseOrderStock(tx: Prisma.TransactionClient, order: Reservation) {
  if (!order.listingId) throw new ConflictException('Order listing is missing');
  const result = await tx.marketplaceListing.updateMany({
    where: { id: order.listingId, availability: { in: ['AVAILABLE','SOLD'] } },
    data: { quantityAvailable: { increment: order.quantity }, availability: 'AVAILABLE', revision: { increment: 1 } },
  });
  if (result.count !== 1) throw new ConflictException('Could not release reserved stock');
}
export async function cancelReservation(tx: Prisma.TransactionClient, order: Reservation, actorId: string) {
  if (order.status !== 'PENDING' && order.status !== 'ACCEPTED') throw new ConflictException('Only active orders can be cancelled');
  const changed = await tx.marketplaceOrder.updateMany({
    where: { id: order.id, status: order.status }, data: { status: 'CANCELLED', lastActorId: actorId },
  });
  if (changed.count !== 1) throw new ConflictException('Order changed; refresh and retry');
  await releaseOrderStock(tx, order);
}
export async function cancelPendingForMember(tx: Prisma.TransactionClient, memberId: string, actorId: string) {
  const orders = await tx.marketplaceOrder.findMany({
    where: { status: 'PENDING', OR: [{ buyerId: memberId }, { sellerId: memberId }] }, orderBy: { id: 'asc' },
  });
  for (const order of orders) await cancelReservation(tx, order, actorId);
}
