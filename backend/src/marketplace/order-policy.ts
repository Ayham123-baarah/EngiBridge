import { ConflictException, ForbiddenException } from '@nestjs/common';

export const orderActions = ['ACCEPT', 'REJECT', 'CANCEL', 'COMPLETE'] as const;
export type OrderAction = typeof orderActions[number];
export type OrderStatus = 'PENDING' | 'ACCEPTED' | 'REJECTED' | 'CANCELLED' | 'COMPLETED';

export function nextOrderStatus(status: OrderStatus, action: OrderAction, buyer: boolean): OrderStatus {
  if (action === 'ACCEPT' || action === 'REJECT') {
    if (buyer) throw new ForbiddenException('Only the seller can accept or reject');
    if (status === 'PENDING') return action === 'ACCEPT' ? 'ACCEPTED' : 'REJECTED';
  } else if (action === 'CANCEL') {
    if (status === 'PENDING' || status === 'ACCEPTED') return 'CANCELLED';
  } else if (action === 'COMPLETE') {
    if (!buyer) throw new ForbiddenException('Only the buyer can confirm receipt');
    if (status === 'ACCEPTED') return 'COMPLETED';
  }
  throw new ConflictException('Order action is not available in its current status');
}

export function releasesStock(status: OrderStatus) {
  return status === 'REJECTED' || status === 'CANCELLED';
}
