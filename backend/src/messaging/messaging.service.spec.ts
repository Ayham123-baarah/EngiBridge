import { describe, expect, it, vi } from 'vitest';
import type { PrismaService } from '../prisma/prisma.service.js';
import { MessagingService } from './messaging.service.js';

const a = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d3';
const b = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d4';
const conversationId = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d5';
const version = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d7';
const row = { id: conversationId,
  participantOne: { id: a, name: 'A', status: 'ACTIVE', photos: [{ version }] },
  participantTwo: { id: b, name: 'B', status: 'ACTIVE', photos: [] },
};
const presented = { id: conversationId,
  participantOne: { id: a, name: 'A', avatarUrl: '/profiles/' + a + '/photos/avatar/' + version },
  participantTwo: { id: b, name: 'B', avatarUrl: null },
};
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
    await expect(service.openConversation(b, a.toUpperCase())).resolves.toEqual(presented);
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
    await expect(service.openConversation(a, b)).resolves.toEqual(presented);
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
    await expect(service.getConversation(a, conversationId)).resolves.toEqual(presented);
    expect(tx.conversation.findFirst).toHaveBeenCalledWith({
      where: { id: conversationId, OR: [{ participantOneId: a }, { participantTwoId: a }] },
      select: { id: true, createdAt: true, updatedAt: true,
        participantOne: { select: { id: true, name: true, status: true, photos: { where: { kind: 'AVATAR' }, select: { version: true }, take: 1 } } },
        participantTwo: { select: { id: true, name: true, status: true, photos: { where: { kind: 'AVATAR' }, select: { version: true }, take: 1 } } } },
    });
  });

  it('does not expose a suspended participant photo or internal metadata', async () => {
    const { service, tx } = fixture();
    tx.conversation.findFirst.mockResolvedValue({
      ...row, participantOne: { ...row.participantOne, status: 'SUSPENDED' },
    });
    const result = await service.getConversation(b, conversationId);
    expect(result.participantOne).toEqual({ id: a, name: 'A', avatarUrl: null });
  });

  it('returns not found for a missing or inaccessible conversation', async () => {
    const { service, tx } = fixture();
    tx.conversation.findFirst.mockResolvedValue(null);
    await expect(service.getConversation(a, conversationId)).rejects.toThrow('Conversation not found');
  });
});

describe('MessagingService — moderator report history', () => {
  it('paginates resolved metadata without fetching conversation content', async () => {
    const findMany = vi.fn().mockResolvedValue([]);
    const count = vi.fn().mockResolvedValue(4);
    const service = new MessagingService({
      chatReport:{findMany,count},user:{findMany:vi.fn().mockResolvedValue([])},
    } as unknown as PrismaService);
    const result = await service.reports('ADMIN',{status:'resolved',page:2});
    expect(findMany).toHaveBeenCalledWith(expect.objectContaining({
      where:{resolvedAt:{not:null}},skip:20,take:21,
      select:{id:true,reporterId:true,reportedId:true,reason:true,detail:true,createdAt:true,resolvedAt:true},
    }));
    expect(result).toEqual({items:[],pendingCount:4,hasMore:false});
    await expect(service.reports('USER',{status:'resolved'})).rejects.toThrow();
    expect(findMany).toHaveBeenCalledTimes(1);
  });
});
