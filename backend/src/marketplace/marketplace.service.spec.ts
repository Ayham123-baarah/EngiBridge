import { describe, expect, it, vi } from 'vitest';
import { PrismaService } from '../prisma/prisma.service.js';
import { MarketplaceService } from './marketplace.service.js';
import { ListingAvailability, ListingStatus } from '../generated/prisma/client.js';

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
      where: { status: ListingStatus.APPROVED, availability: ListingAvailability.AVAILABLE },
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
    });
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
    await service.create(userId, body);
    expect(create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ categoryId: 1, subcategoryId: null }),
    }));
  });

  const details = { title: 'Stepper motor', description: 'Working stepper motor',
    priceIls: 20, quantityAvailable: 1, itemCondition: 'used', categoryId: 1,
    subcategoryId: 2, revision: 0 };
  const owned = { id: listingId, sellerId: userId, status: ListingStatus.APPROVED,
    availability: ListingAvailability.AVAILABLE, revision: 0, imageFiles: [] };

  it('blocks edits and removal by non-owners', async () => {
    const { service, findUnique, updateMany } = fixture();
    findUnique.mockResolvedValue({ ...owned, sellerId: 'other' });
    await expect(service.edit(listingId, userId, details)).rejects.toThrow('Listing not found');
    await expect(service.archive(listingId, userId, 0)).rejects.toThrow('Listing not found');
    await expect(service.markSold(listingId, userId, 0)).rejects.toThrow('Listing not found');
    expect(updateMany).not.toHaveBeenCalled();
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
