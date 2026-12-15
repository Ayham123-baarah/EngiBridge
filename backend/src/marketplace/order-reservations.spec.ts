import { describe, expect, it, vi } from 'vitest';
import type { Prisma } from '../generated/prisma/client.js';
import { cancelPendingForMember, cancelReservation } from './order-reservations.js';

function fixture() {
  const updateOrder=vi.fn().mockResolvedValue({count:1});
  const updateListing=vi.fn().mockResolvedValue({count:1});
  const order={id:'order',listingId:'listing',quantity:2,status:'PENDING'};
  const findMany=vi.fn().mockResolvedValue([order]);
  const tx={marketplaceOrder:{updateMany:updateOrder,findMany},marketplaceListing:{updateMany:updateListing}} as unknown as Prisma.TransactionClient;
  return {tx,order,updateOrder,updateListing,findMany};
}

describe('order reservations',()=>{
  it('restores stock after a successful cancellation',async()=>{
    const {tx,order,updateOrder,updateListing}=fixture();
    await cancelReservation(tx,order,'actor');
    expect(updateOrder).toHaveBeenCalledWith({where:{id:'order',status:'PENDING'},data:{status:'CANCELLED',lastActorId:'actor'}});
    expect(updateListing).toHaveBeenCalledWith({where:{id:'listing',availability:{in:['AVAILABLE','SOLD']}},
      data:{quantityAvailable:{increment:2},availability:'AVAILABLE',revision:{increment:1}}});
  });
  it('does not release stock after a concurrent or terminal transition',async()=>{
    const {tx,order,updateOrder,updateListing}=fixture();
    await expect(cancelReservation(tx,{...order,status:'COMPLETED'},'actor')).rejects.toThrow();
    expect(updateOrder).not.toHaveBeenCalled();
    updateOrder.mockResolvedValue({count:0});
    await expect(cancelReservation(tx,order,'actor')).rejects.toThrow();
    expect(updateListing).not.toHaveBeenCalled();
  });
  it('selects only pending orders for automatic member cancellation',async()=>{
    const {tx,findMany,updateListing}=fixture();
    await cancelPendingForMember(tx,'member','actor');
    expect(findMany).toHaveBeenCalledWith({where:{status:'PENDING',OR:[{buyerId:'member'},{sellerId:'member'}]},orderBy:{id:'asc'}});
    expect(updateListing).toHaveBeenCalledTimes(1);
  });
});
