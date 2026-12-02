import { describe, expect, it, vi } from 'vitest';
import type { PrismaService } from '../prisma/prisma.service.js';
import { MessagingService } from './messaging.service.js';

const a = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d3';
const b = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d4';
const cid = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d5';
const key = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d6';
const lid = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d7';
const row = { id: key, type: 'LISTING', body: '', listingId: lid };
const publicRow = { id: lid, title: 'ESP32', priceIls: 35, imageFiles: ['a.webp'] };
function fixture() {
  const tx = {
    $queryRaw: vi.fn().mockResolvedValue([]),
    user: { findMany: vi.fn().mockResolvedValue([a, b].map(id => ({ id, status: 'ACTIVE', emailVerifiedAt: new Date() }))) },
    conversation: { findFirst: vi.fn().mockResolvedValue({ participantOneId: a, participantTwoId: b }), update: vi.fn() },
    message: { findUnique: vi.fn().mockResolvedValue(null), create: vi.fn().mockResolvedValue(row), findMany: vi.fn().mockResolvedValue([row]) },
    marketplaceListing: { findFirst: vi.fn().mockResolvedValue({ id: lid }), findMany: vi.fn().mockResolvedValue([publicRow]) },
  };
  const transaction = vi.fn(async (fn: (client: typeof tx) => Promise<unknown>) => fn(tx));
  return { tx, service: new MessagingService({ ...tx, $transaction: transaction } as unknown as PrismaService) };
}
describe('MessagingService — listing shares', () => {
  it('creates a caption-free listing message and returns only a public card', async () => {
    const { service, tx } = fixture();
    const result = await service.shareListing(a, cid, key, lid);
    expect(result).toEqual({ id: key, type: 'LISTING', body: '', listing: {
      id: lid, title: 'ESP32', priceIls: '35', imageUrl: '/marketplace/' + lid + '/images/a.webp',
    } });
    expect(tx.message.create).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ type: 'LISTING', listingId: lid, body: '', senderId: a }),
    }));
  });
  it('rejects unavailable listings before persistence', async () => {
    const { service, tx } = fixture();
    tx.marketplaceListing.findFirst.mockResolvedValue(null);
    await expect(service.shareListing(a, cid, key, lid)).rejects.toThrow('Listing not available');
    expect(tx.message.create).not.toHaveBeenCalled();
  });
  it('returns the existing message on retry without updating activity', async () => {
    const { service, tx } = fixture();
    tx.message.findUnique.mockResolvedValue(row);
    tx.marketplaceListing.findMany.mockResolvedValue([]);
    await expect(service.shareListing(a, cid, key, lid)).resolves.toMatchObject({ listing: null });
    expect(tx.message.create).not.toHaveBeenCalled();
    expect(tx.conversation.update).not.toHaveBeenCalled();
  });
  it('redacts hidden listing references from history', async () => {
    const { service, tx } = fixture();
    tx.marketplaceListing.findMany.mockResolvedValue([]);
    const result = await service.getMessages(a, cid);
    expect(result.messages).toEqual([{ id: key, type: 'LISTING', body: '', listing: null }]);
    expect(tx.marketplaceListing.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: { in: [lid] }, status: 'APPROVED', availability: 'AVAILABLE',
        seller: { status: 'ACTIVE', emailVerifiedAt: { not: null } } },
    }));
  });
});
