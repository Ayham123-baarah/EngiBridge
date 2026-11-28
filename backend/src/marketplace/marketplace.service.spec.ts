import { describe, expect, it, vi } from 'vitest';
import { PrismaService } from '../prisma/prisma.service.js';
import { MarketplaceService } from './marketplace.service.js';
import { ListingStatus } from '../generated/prisma/client.js';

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
      where: { status: ListingStatus.APPROVED },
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

  it('blocks USER moderation', () => {
    const { service } = fixture();
    expect(() => service.requireModerator('USER')).toThrow();
    expect(() => service.requireModerator('OWNER')).not.toThrow();
  });

  it('rejects reviews without a rejection reason', async () => {
    const { service, updateMany } = fixture();
    await expect(service.review(listingId, {
      status: ListingStatus.REJECTED,
      rejectionReason: ' ',
    })).rejects.toThrow('Rejection reason is required');
    expect(updateMany).not.toHaveBeenCalled();
  });

  it('only updates a pending listing once', async () => {
    const { service, findUnique, updateMany } = fixture();
    findUnique.mockResolvedValueOnce({ id: listingId, status: ListingStatus.PENDING })
      .mockResolvedValueOnce({ id: listingId, status: ListingStatus.APPROVED });
    updateMany.mockResolvedValue({ count: 1 });
    await expect(service.review(listingId, { status: ListingStatus.APPROVED }))
      .resolves.toMatchObject({ status: ListingStatus.APPROVED });
    expect(updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: listingId, status: ListingStatus.PENDING },
    }));
  });
});
