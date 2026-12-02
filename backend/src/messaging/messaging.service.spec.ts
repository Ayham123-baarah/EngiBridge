import { describe, expect, it, vi } from 'vitest';
import type { PrismaService } from '../prisma/prisma.service.js';
import { MessagingService } from './messaging.service.js';

const a = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d3';
const b = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d4';
const conversationId = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d5';
const row = { id: conversationId };
const eligible = (id: string) => ({ id, status: 'ACTIVE', emailVerifiedAt: new Date() });

function fixture() {
  const tx = {
    $queryRaw: vi.fn().mockResolvedValue([]),
    user: { findMany: vi.fn().mockResolvedValue([eligible(a), eligible(b)]) },
    conversation: {
      findUnique: vi.fn().mockResolvedValue(null),
      create: vi.fn().mockResolvedValue(row),
      findFirst: vi.fn().mockResolvedValue(row),
    },
  };
  const transaction = vi.fn(async (fn: (client: typeof tx) => Promise<unknown>) => fn(tx));
  const service = new MessagingService({ ...tx, $transaction: transaction } as unknown as PrismaService);
  return { service, tx, transaction };
}

describe('MessagingService — direct conversations', () => {
  it('sorts both IDs, locks both accounts, creates one canonical pair', async () => {
    const { service, tx } = fixture();
    await expect(service.openConversation(b, a.toUpperCase())).resolves.toEqual(row);
    expect(tx.$queryRaw).toHaveBeenCalledTimes(2);
    expect(tx.$queryRaw.mock.calls[0][1]).toBe(a);
    expect(tx.$queryRaw.mock.calls[1][1]).toBe(b);
    expect(tx.conversation.create).toHaveBeenCalledWith(expect.objectContaining({
      data: { participantOneId: a, participantTwoId: b },
    }));
  });

  it('returns the existing conversation without updating its timestamps', async () => {
    const { service, tx } = fixture();
    tx.conversation.findUnique.mockResolvedValue(row);
    await expect(service.openConversation(a, b)).resolves.toEqual(row);
    expect(tx.conversation.create).not.toHaveBeenCalled();
  });

  it('rejects self messaging including mixed UUID case', async () => {
    const { service, transaction } = fixture();
    await expect(service.openConversation(a, a.toUpperCase())).rejects.toThrow('yourself');
    expect(transaction).not.toHaveBeenCalled();
  });

  it.each([undefined, { ...eligible(b), status: 'SUSPENDED' }, { ...eligible(b), emailVerifiedAt: null }])(
    'rejects an unavailable recipient', async other => {
      const { service, tx } = fixture();
      tx.user.findMany.mockResolvedValue(other ? [eligible(a), other] : [eligible(a)]);
      await expect(service.openConversation(a, b)).rejects.toThrow('Recipient is unavailable');
      expect(tx.conversation.create).not.toHaveBeenCalled();
    },
  );

  it('rechecks the initiating account within the transaction', async () => {
    const { service, tx } = fixture();
    tx.user.findMany.mockResolvedValue([{ ...eligible(a), status: 'SUSPENDED' }, eligible(b)]);
    await expect(service.openConversation(a, b)).rejects.toThrow('Messaging is unavailable');
    expect(tx.conversation.create).not.toHaveBeenCalled();
  });

  it('restricts retrieval to membership and safe participant fields', async () => {
    const { service, tx } = fixture();
    await expect(service.getConversation(a, conversationId)).resolves.toEqual(row);
    expect(tx.conversation.findFirst).toHaveBeenCalledWith({
      where: { id: conversationId, OR: [{ participantOneId: a }, { participantTwoId: a }] },
      select: { id: true, createdAt: true, updatedAt: true,
        participantOne: { select: { id: true, name: true } },
        participantTwo: { select: { id: true, name: true } } },
    });
  });

  it('returns not found for a missing or inaccessible conversation', async () => {
    const { service, tx } = fixture();
    tx.conversation.findFirst.mockResolvedValue(null);
    await expect(service.getConversation(a, conversationId)).rejects.toThrow('Conversation not found');
  });
});
