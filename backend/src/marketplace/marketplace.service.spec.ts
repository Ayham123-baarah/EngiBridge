import { describe, expect, it, vi } from 'vitest';
import { PrismaService } from '../prisma/prisma.service.js';
import { MarketplaceService } from './marketplace.service.js';
import { ListingAvailability, ListingStatus } from '../generated/prisma/client.js';

vi.mock('./listing-images.js', async (importOriginal) => {
  const actual = await importOriginal<typeof import('./listing-images.js')>();
  return { ...actual, storeImages: vi.fn().mockResolvedValue(['stored.webp']),
    appendImages: vi.fn().mockImplementation(async (_id, files) => files.map(() => 'new.webp')),
    removeImageFiles: vi.fn().mockResolvedValue(undefined) };
});

const photo = { buffer: Buffer.from('fixture') };
const userId = 'ada0e5be-a10e-4a51-9dc9-f6c1ce12a861';
const listingId = 'b5e8ef02-5fc7-4b9d-9808-833c9454cb81';

function fixture() {
  const findMany = vi.fn();
  const findUnique = vi.fn();
  const create = vi.fn();
  const updateMany = vi.fn();
  const category = vi.fn().mockResolvedValue({ id: 1 });
  const subcategory = vi.fn().mockResolvedValue({ categoryId: 1 });
  const subCount = vi.fn().mockResolvedValue(1);
  const prisma = {
    catalogCategory: { findUnique: category },
    catalogSubcategory: { findUnique: subcategory, count: subCount },
    marketplaceListing: { findMany, findUnique, create, updateMany },
  } as unknown as PrismaService;
  const service = new MarketplaceService(prisma);
  return { service, findMany, findUnique, create, updateMany, category, subcategory, subCount };
}

describe('MarketplaceService', () => {
  it('allows only approved listings in public feed', async () => {
    const { service, findMany } = fixture();
    findMany.mockResolvedValue([]);
    await service.approved();
    expect(findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { status: ListingStatus.APPROVED, availability: ListingAvailability.AVAILABLE,
        quantityAvailable:{gt:0},seller:{status:'ACTIVE',emailVerifiedAt:{not:null}} },
      select: expect.objectContaining({ createdAt: true }),
    }));
  });

  it('takes listing seller and pending status from verified backend', async () => {
    const { service, create } = fixture();
    create.mockResolvedValue({ id: listingId, status: 'PENDING' });
    await service.create(userId, {
      title: '  Stepper motor  ',
      description: '  High torque NEMA 23 motor  ',
      priceIls: 150,
      quantityAvailable: 1,
      itemCondition: 'used', categoryId: 1, subcategoryId: 2,
      specifications: ['Voltage: 5 V'],
    }, [photo]);
    expect(create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({
        sellerId: userId, categoryId: 1, subcategoryId: 2,
        title: 'Stepper motor',
        status: ListingStatus.PENDING,
      }),
    }));
  });

  it('rejects missing or mismatched subcategories before creating a listing', async () => {
    const { service, create, subcategory, subCount, category } = fixture();
    const body = { title: 'Stepper motor', description: 'Working stepper motor',
      priceIls: 20, quantityAvailable: 1, itemCondition: 'used', categoryId: 1 };
    await expect(service.create(userId, body)).rejects.toThrow('Select a subcategory');
    subcategory.mockResolvedValue({ categoryId: 9 });
    await expect(service.create(userId, { ...body, subcategoryId: 2 }))
      .rejects.toThrow('Subcategory must belong to selected category');
    category.mockResolvedValueOnce(null);
    await expect(service.create(userId, body)).rejects.toThrow('Category not found');
    expect(create).not.toHaveBeenCalled();
    subCount.mockResolvedValue(0);
    create.mockResolvedValue({ id: listingId });
    await expect(service.create(userId, body)).rejects.toThrow('Choose 1 to 5 images');
    await service.create(userId, body, [photo]);
    expect(create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ categoryId: 1, subcategoryId: null }),
    }));
  });

  const details = { title: 'Stepper motor', description: 'Working stepper motor',
    priceIls: 20, quantityAvailable: 1, itemCondition: 'used', categoryId: 1,
    subcategoryId: 2, revision: 0 };
  const owned = { id: listingId, sellerId: userId, status: ListingStatus.APPROVED,
    availability: ListingAvailability.AVAILABLE, revision: 0, imageFiles: ['existing.webp'] };

  it('blocks edits and removal by non-owners', async () => {
    const { service, findUnique, updateMany } = fixture();
    findUnique.mockResolvedValue({ ...owned, sellerId: 'other' });
    await expect(service.edit(listingId, userId, details)).rejects.toThrow('Listing not found');
    await expect(service.archive(listingId, userId, 0)).rejects.toThrow('Listing not found');
    await expect(service.markSold(listingId, userId, 0)).rejects.toThrow('Listing not found');
    expect(updateMany).not.toHaveBeenCalled();
  });

  it('updates remaining units, marks zero stock sold and restocks approved listings',async()=>{
    const {service,findUnique,updateMany}=fixture();
    findUnique.mockResolvedValue(owned);
    updateMany.mockResolvedValue({count:1});
    await expect(service.updateStock(listingId,userId,0,3)).resolves.toMatchObject({quantityAvailable:3,availability:'AVAILABLE',revision:1});
    expect(updateMany).toHaveBeenLastCalledWith({where:{id:listingId,sellerId:userId,revision:0,status:'APPROVED',availability:'AVAILABLE',
        orders:{none:{status:{in:['PENDING','ACCEPTED']}}}},
      data:{quantityAvailable:3,availability:'AVAILABLE',revision:{increment:1}}});
    await expect(service.updateStock(listingId,userId,0,0)).resolves.toMatchObject({availability:'SOLD'});
    findUnique.mockResolvedValue({...owned,availability:'SOLD',revision:1});
    await expect(service.updateStock(listingId,userId,1,2)).resolves.toMatchObject({availability:'AVAILABLE',quantityAvailable:2});
    await expect(service.updateStock(listingId,userId,0,2)).rejects.toThrow('Listing changed');
    await expect(service.updateStock(listingId,'other',1,2)).rejects.toThrow('Listing not found');
    await expect(service.updateStock(listingId,userId,1,-1)).rejects.toThrow('Invalid stock');
    findUnique.mockResolvedValue({...owned,status:'REJECTED'});
    await expect(service.updateStock(listingId,userId,0,2)).rejects.toThrow('Only approved listings');
    expect(updateMany).toHaveBeenCalledTimes(3);
  });

  it('preserves active order reservations across seller listing mutations', async () => {
    const { service, findUnique, updateMany } = fixture();
    findUnique.mockResolvedValue(owned);
    updateMany.mockResolvedValue({ count: 0 });
    const reservationGuard = { none: { status: { in: ['PENDING', 'ACCEPTED'] } } };
    await expect(service.updateStock(listingId, userId, 0, 5)).rejects.toThrow('Listing changed');
    await expect(service.markSold(listingId, userId, 0)).rejects.toThrow('Listing changed');
    await expect(service.archive(listingId, userId, 0)).rejects.toThrow('Listing changed');
    await expect(service.edit(listingId, userId, details)).rejects.toThrow('Listing changed');
    expect(updateMany).toHaveBeenCalledTimes(4);
    for (const [query] of updateMany.mock.calls) {
      expect(query.where.orders).toEqual(reservationGuard);
    }
  });

  it('resubmits approved edits for moderation and checks the revision', async () => {
    const { service, findUnique, updateMany } = fixture();
    findUnique.mockResolvedValue(owned);
    updateMany.mockResolvedValue({ count: 1 });
    await expect(service.edit(listingId, userId, details))
      .resolves.toMatchObject({ status: ListingStatus.PENDING, revision: 1 });
    expect(updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ sellerId: userId, revision: 0, availability: ListingAvailability.AVAILABLE }),
      data: expect.objectContaining({ status: ListingStatus.PENDING, rejectionReason: null, revision: { increment: 1 } }),
    }));
    await expect(service.edit(listingId, userId, { ...details, revision: 8 }))
      .rejects.toThrow('Listing changed');
    updateMany.mockResolvedValue({ count: 0 });
    await expect(service.edit(listingId, userId, details)).rejects.toThrow('Listing changed');
  });

  it('requires at least one photo on edit and permits a new cover', async () => {
    const { service, findUnique, updateMany } = fixture();
    findUnique.mockResolvedValue(owned);
    updateMany.mockResolvedValue({ count: 1 });
    await expect(service.edit(listingId, userId, { ...details, retainImageFiles: [] })).rejects.toThrow('At least one photo');
    await expect(service.edit(listingId, userId, { ...details, photoOrder: [1, 1] }, [photo])).rejects.toThrow('Invalid photo order');
    await service.edit(listingId, userId, { ...details, photoOrder: [1, 0] }, [photo]);
    expect(updateMany).toHaveBeenCalledWith(expect.objectContaining({ data: expect.objectContaining({ imageFiles: ['new.webp', 'existing.webp'] }) }));
  });

  it('does not allow retaining photos from other listings', async () => {
    const { service, findUnique, updateMany } = fixture();
    findUnique.mockResolvedValue(owned);
    await expect(service.edit(listingId, userId, { ...details, retainImageFiles: ['foreign.webp'] }))
      .rejects.toThrow('Invalid retained photos');
    expect(updateMany).not.toHaveBeenCalled();
  });

  it('rejects an administrator review of an outdated version', async () => {
    const { service, findUnique, updateMany } = fixture();
    findUnique.mockResolvedValue({ ...owned, status: ListingStatus.PENDING, revision: 1 });
    await expect(service.review(listingId, { status: ListingStatus.APPROVED, revision: 0 }))
      .rejects.toThrow('Listing changed');
    expect(updateMany).not.toHaveBeenCalled();
  });

  it('marks approved listings sold without changing moderation status', async () => {
    const { service, findUnique, updateMany } = fixture();
    findUnique.mockResolvedValue(owned);
    updateMany.mockResolvedValue({ count: 1 });
    await service.markSold(listingId, userId, 0);
    expect(updateMany).toHaveBeenCalledWith(expect.objectContaining({
      data: { availability: ListingAvailability.SOLD, quantityAvailable: 0, revision: { increment: 1 } },
    }));
    findUnique.mockResolvedValue({ ...owned, status: ListingStatus.PENDING });
    await expect(service.markSold(listingId, userId, 0)).rejects.toThrow('Only published');
  });

  it('archives without hard-deleting and excludes archived listings from mine', async () => {
    const { service, findUnique, updateMany, findMany } = fixture();
    findUnique.mockResolvedValue(owned);
    updateMany.mockResolvedValue({ count: 1 });
    await service.archive(listingId, userId, 0);
    expect(updateMany).toHaveBeenCalledWith(expect.objectContaining({
      data: { availability: ListingAvailability.ARCHIVED, revision: { increment: 1 } },
    }));
    findMany.mockResolvedValue([]);
    await service.mine(userId);
    expect(findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { sellerId: userId, availability: { not: ListingAvailability.ARCHIVED } },
    }));
  });

  it('blocks USER moderation', () => {
    const { service } = fixture();
    expect(() => service.requireModerator('USER')).toThrow();
    expect(() => service.requireModerator('OWNER')).not.toThrow();
  });

  it('rejects reviews without a rejection reason', async () => {
    const { service, updateMany } = fixture();
    await expect(service.review(listingId, {
      status: ListingStatus.REJECTED, revision: 0,
      rejectionReason: ' ',
    })).rejects.toThrow('Rejection reason is required');
    expect(updateMany).not.toHaveBeenCalled();
  });

  it('only updates a pending listing once', async () => {
    const { service, findUnique, updateMany } = fixture();
    findUnique.mockResolvedValueOnce({ id: listingId, status: ListingStatus.PENDING, availability: ListingAvailability.AVAILABLE, revision: 0 })
      .mockResolvedValueOnce({ id: listingId, status: ListingStatus.APPROVED });
    updateMany.mockResolvedValue({ count: 1 });
    await expect(service.review(listingId, { status: ListingStatus.APPROVED, revision: 0 }))
      .resolves.toMatchObject({ status: ListingStatus.APPROVED });
    expect(updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: listingId, status: ListingStatus.PENDING, availability: ListingAvailability.AVAILABLE, revision: 0 },
    }));
  });
});
