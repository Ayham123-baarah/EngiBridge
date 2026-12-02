import { describe, expect, it, vi } from 'vitest';
import type { PrismaService } from '../prisma/prisma.service.js';
import { MessagingService } from './messaging.service.js';

const a = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d3';
const b = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d4';
const cid = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d5';
const key = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d6';
const mid = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d7';
const now = new Date();
const row = { id: mid, type: 'TEXT', body: 'Hello', createdAt: now };

function fixture() {
  const tx = {
    $queryRaw: vi.fn().mockResolvedValue([]),
    user: { findMany: vi.fn().mockResolvedValue([a,b].map(id => ({ id, status: 'ACTIVE', emailVerifiedAt: now }))) },
    conversation: {
      findFirst: vi.fn().mockResolvedValue({ id: cid, participantOneId: a, participantTwoId: b }),
      update: vi.fn().mockResolvedValue({ id: cid }),
    },
    message: {
      findUnique: vi.fn().mockResolvedValue(null),
      create: vi.fn().mockResolvedValue(row),
      findFirst: vi.fn().mockResolvedValue({ id: mid, createdAt: now }),
      findMany: vi.fn().mockResolvedValue([row]),
    },
  };
  const transaction = vi.fn(async (fn: (client: typeof tx) => Promise<unknown>) => fn(tx));
  return { tx, service: new MessagingService({ ...tx, $transaction: transaction } as unknown as PrismaService) };
}

describe('MessagingService — text messages', () => {
  it('persists trimmed text and updates the conversation inside the transaction', async () => {
    const { service, tx } = fixture();
    await expect(service.sendText(a, cid, key.toUpperCase(), ' Hello ')).resolves.toEqual(row);
    expect(tx.message.create).toHaveBeenCalledWith(expect.objectContaining({
      data: { conversationId: cid, senderId: a, clientMessageId: key, type: 'TEXT', body: 'Hello', createdAt: expect.any(Date) },
    }));
    expect(tx.conversation.update).toHaveBeenCalledWith({ where: { id: cid }, data: { updatedAt: expect.any(Date) } });
  });

  it('returns the persisted message on retry without changing inbox order', async () => {
    const { service, tx } = fixture();
    tx.message.findUnique.mockResolvedValue(row);
    await expect(service.sendText(a, cid, key, 'Hello')).resolves.toEqual(row);
    expect(tx.message.create).not.toHaveBeenCalled();
    expect(tx.conversation.update).not.toHaveBeenCalled();
  });

  it('rejects reusing the same key with a different body', async () => {
    const { service, tx } = fixture();
    tx.message.findUnique.mockResolvedValue(row);
    await expect(service.sendText(a, cid, key, 'Different')).rejects.toThrow('already used');
    expect(tx.message.create).not.toHaveBeenCalled();
  });

  it('rejects nonparticipants before reading message data', async () => {
    const { service, tx } = fixture();
    tx.conversation.findFirst.mockResolvedValue(null);
    await expect(service.sendText(a, cid, key, 'Hello')).rejects.toThrow('Conversation not found');
    await expect(service.getMessages(a, cid)).rejects.toThrow('Conversation not found');
    expect(tx.message.findUnique).not.toHaveBeenCalled();
    expect(tx.message.findMany).not.toHaveBeenCalled();
  });

  it('blocks a new send when either member has blocked the conversation', async () => {
    const { service, tx } = fixture();
    for (const flags of [{ blockedByOne: true }, { blockedByTwo: true }]) {
      tx.conversation.findFirst.mockResolvedValue({ id: cid, participantOneId: a, participantTwoId: b, ...flags });
      await expect(service.sendText(a, cid, key, 'Hello')).rejects.toThrow('blocked');
    }
    expect(tx.message.create).not.toHaveBeenCalled();
  });

  it('rechecks both participants before sending', async () => {
    const { service, tx } = fixture();
    tx.user.findMany.mockResolvedValue([
      { id: a, status: 'ACTIVE', emailVerifiedAt: now },
      { id: b, status: 'SUSPENDED', emailVerifiedAt: now },
    ]);
    await expect(service.sendText(a, cid, key, 'Hello')).rejects.toThrow('Messaging is unavailable');
    expect(tx.message.create).not.toHaveBeenCalled();
  });

  it.each(['   ', 'x'.repeat(2001), 'x\u0000y'])('rejects invalid text', async body => {
    const { service, tx } = fixture();
    await expect(service.sendText(a, cid, key, body)).rejects.toThrow('valid characters');
    expect(tx.message.create).not.toHaveBeenCalled();
  });

  it('returns a bounded newest-first page and the last returned ID as cursor', async () => {
    const { service, tx } = fixture();
    tx.message.findMany.mockResolvedValue([row, { ...row, id: key }]);
    await expect(service.getMessages(a, cid, 1)).resolves.toEqual({ messages: [row], hasMore: true, nextCursor: mid });
    expect(tx.message.findMany).toHaveBeenCalledWith(expect.objectContaining({
      take: 2, orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
    }));
  });

  it('rejects foreign or missing cursors', async () => {
    const { service, tx } = fixture();
    tx.message.findFirst.mockResolvedValue(null);
    await expect(service.getMessages(a, cid, 30, mid)).rejects.toThrow('Invalid message cursor');
    expect(tx.message.findMany).not.toHaveBeenCalled();
  });
});
