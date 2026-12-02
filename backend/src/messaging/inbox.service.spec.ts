import { describe, expect, it, vi } from 'vitest';
import type { PrismaService } from '../prisma/prisma.service.js';
import { MessagingService } from './messaging.service.js';

const a = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d3';
const b = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d4';
const cid = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d5';
const mid = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d6';
const now = new Date();
const row = {
  id: cid, createdAt: now, updatedAt: now,
  participantOne: { id: a, name: 'A', status: 'ACTIVE', photos: [] }, participantTwo: { id: b, name: 'B', status: 'ACTIVE', photos: [] },
  messages: [{ id: mid, senderId: b, body: 'Hello' }], _count: { messages: 1 },
};
function fixture() {
  const tx = {
    conversation: {
      findFirst: vi.fn().mockResolvedValue({ id: cid, updatedAt: now }),
      findMany: vi.fn().mockResolvedValue([row]),
    },
    message: {
      count: vi.fn().mockResolvedValue(3),
      updateMany: vi.fn().mockResolvedValue({ count: 1 }),
    },
  };
  const transaction = vi.fn(async (fn: (client: typeof tx) => Promise<unknown>) => fn(tx));
  return { tx, service: new MessagingService({ ...tx, $transaction: transaction } as unknown as PrismaService) };
}
describe('MessagingService — inbox and read acknowledgements', () => {
  it('returns private nonempty conversations with the last message and incoming unread count', async () => {
    const { service, tx } = fixture();
    await expect(service.getInbox(a)).resolves.toEqual({
      conversations: [{
        id: cid, createdAt: now, updatedAt: now,
        participantOne: { id: a, name: 'A', avatarUrl: null }, participantTwo: { id: b, name: 'B', avatarUrl: null },
        lastMessage: row.messages[0], unreadCount: 1,
      }], hasMore: false, nextCursor: null,
    });
    expect(tx.conversation.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { OR: [{ participantOneId: a }, { participantTwoId: a }], messages: { some: {} } },
      orderBy: [{ updatedAt: 'desc' }, { id: 'desc' }], take: 31,
      select: expect.objectContaining({
        _count: { select: { messages: { where: { senderId: { not: a }, readAt: null } } } },
      }),
    }));
  });
  it('bounds inbox pages and returns the last displayed ID as the cursor', async () => {
    const { service, tx } = fixture();
    tx.conversation.findMany.mockResolvedValue([row, { ...row, id: mid }]);
    await expect(service.getInbox(a, 1)).resolves.toMatchObject({ hasMore: true, nextCursor: cid });
    expect(tx.conversation.findMany).toHaveBeenCalledWith(expect.objectContaining({ take: 2 }));
  });
  it('rejects a foreign or missing inbox cursor', async () => {
    const { service, tx } = fixture();
    tx.conversation.findFirst.mockResolvedValue(null);
    await expect(service.getInbox(a, 30, cid)).rejects.toThrow('Invalid conversation cursor');
    expect(tx.conversation.findMany).not.toHaveBeenCalled();
  });
  it('counts incoming unread messages only in the authenticated user’s conversations', async () => {
    const { service, tx } = fixture();
    await expect(service.getUnreadCount(a)).resolves.toEqual({ unreadCount: 3 });
    expect(tx.message.count).toHaveBeenCalledWith({ where: {
      senderId: { not: a }, readAt: null,
      conversation: { is: { OR: [{ participantOneId: a }, { participantTwoId: a }] } },
    } });
  });
  it('updates only selected unread incoming messages and deduplicates normalized IDs', async () => {
    const { service, tx } = fixture();
    await expect(service.markRead(a, cid, [mid, mid.toUpperCase()])).resolves.toEqual({ updatedCount: 1 });
    expect(tx.message.updateMany).toHaveBeenCalledWith({
      where: {
        conversationId: cid, conversation: { is: { id: cid, OR: [{ participantOneId: a }, { participantTwoId: a }] } },
        id: { in: [mid] }, senderId: { not: a }, readAt: null,
      }, data: { readAt: expect.any(Date) },
    });
  });
  it('rejects nonparticipant read acknowledgements', async () => {
    const { service, tx } = fixture();
    tx.conversation.findFirst.mockResolvedValue(null);
    await expect(service.markRead(a, cid, [mid])).rejects.toThrow('Conversation not found');
    expect(tx.message.updateMany).not.toHaveBeenCalled();
  });
});
