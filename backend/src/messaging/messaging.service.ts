import { BadRequestException, ConflictException, ForbiddenException, Injectable, NotFoundException, Optional } from '@nestjs/common';
import type { Prisma } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { MessagingRealtimeService } from './messaging-realtime.service.js';

const publicParticipant = {
  id: true, name: true, status: true,
  photos: { where: { kind: 'AVATAR' }, select: { version: true }, take: 1 },
} as const;
type ParticipantRow = Prisma.UserGetPayload<{ select: typeof publicParticipant }>;

function presentParticipant(row: ParticipantRow) {
  const version = row.photos[0]?.version;
  return { id: row.id, name: row.name, avatarUrl: row.status === 'ACTIVE' && version
    ? '/profiles/' + row.id + '/photos/avatar/' + version : null };
}

function presentConversation<T extends { participantOne: ParticipantRow; participantTwo: ParticipantRow }>(row: T) {
  const { participantOne, participantTwo, ...rest } = row;
  return { ...rest, participantOne: presentParticipant(participantOne), participantTwo: presentParticipant(participantTwo) };
}
const conversationSelect = {
  id: true,
  createdAt: true,
  updatedAt: true,
  participantOne: { select: publicParticipant },
  participantTwo: { select: publicParticipant },
} as const;

const messageSelect = {
  id: true, conversationId: true, senderId: true, clientMessageId: true,
  type: true, body: true, createdAt: true, readAt: true,
} as const;

const sharedMessageSelect = { ...messageSelect, listingId: true } as const;
type StoredMessage = Prisma.MessageGetPayload<{ select: typeof sharedMessageSelect }>;

const publicListing = {
  status: 'APPROVED', availability: 'AVAILABLE',
  seller: { status: 'ACTIVE', emailVerifiedAt: { not: null } },
} as const;

function membership(actorId: string, id: string) {
  return { id, OR: [{ participantOneId: actorId }, { participantTwoId: actorId }] };
}

@Injectable()
export class MessagingService {
  constructor(private readonly prisma: PrismaService, @Optional() private readonly realtime?: MessagingRealtimeService) {}

  async searchRecipients(actorId: string, rawQuery: string) {
    const query = rawQuery.trim();
    if (query.length < 1 || query.length > 80) throw new BadRequestException('Enter 1–80 characters');
    // Treat LIKE metacharacters literally, not as a directory-wide wildcard.
    const literal = query.replace(/[\\%_]/g, '\\$&');
    const rows = await this.prisma.user.findMany({
      where: { id: { not: actorId }, status: 'ACTIVE', emailVerifiedAt: { not: null },
        name: { contains: literal, mode: 'insensitive' } },
      orderBy: [{ name: 'asc' }, { id: 'asc' }], take: 20,
      select: publicParticipant,
    });
    return { items: rows.map(presentParticipant) };
  }

  async openConversation(actorId: string, recipientId: string) {
    const actor = actorId.toLowerCase();
    const recipient = recipientId.toLowerCase();
    if (actor === recipient) {
      throw new BadRequestException('You cannot start a conversation with yourself');
    }
    const [participantOneId, participantTwoId] = [actor, recipient].sort();
    return this.prisma.$transaction(async (tx) => {
      // Lock both accounts in the same order as account deletion. This also
      // serializes simultaneous conversation starts for this pair.
      for (const id of [participantOneId, participantTwoId]) {
        await tx.$queryRaw`SELECT "id" FROM "User" WHERE "id" = ${id}::uuid FOR UPDATE`;
      }
      const users = await tx.user.findMany({
        where: { id: { in: [actor, recipient] } },
        select: { id: true, status: true, emailVerifiedAt: true },
      });
      const current = users.find(user => user.id === actor);
      const other = users.find(user => user.id === recipient);
      if (!current || current.status !== 'ACTIVE' || !current.emailVerifiedAt) {
        throw new ForbiddenException('Messaging is unavailable for this account');
      }
      if (!other || other.status !== 'ACTIVE' || !other.emailVerifiedAt) {
        throw new NotFoundException('Recipient is unavailable');
      }

      const pair = { participantOneId, participantTwoId };
      const existing = await tx.conversation.findUnique({
        where: { participantOneId_participantTwoId: pair },
        select: conversationSelect,
      });
      if (existing) return presentConversation(existing);
      return presentConversation(await tx.conversation.create({
        data: pair,
        select: conversationSelect,
      }));
    }, { isolationLevel: 'ReadCommitted' });
  }

  async getConversation(actorId: string, conversationId: string) {
    // A single filtered query hides whether a private conversation exists.
    // No role-based override: administrators must also be participants.
    const conversation = await this.prisma.conversation.findFirst({
      where: {
        id: conversationId,
        OR: [{ participantOneId: actorId }, { participantTwoId: actorId }],
      },
      select: conversationSelect,
    });
    if (!conversation) throw new NotFoundException('Conversation not found');
    return presentConversation(conversation);
  }

  async sendText(actorId: string, conversationId: string, clientMessageId: string, rawBody: string) {
    return this.sendMessage(actorId, conversationId, clientMessageId, rawBody);
  }

  async shareListing(actorId: string, conversationId: string, clientMessageId: string, listingId: string, body = '') {
    return this.sendMessage(actorId, conversationId, clientMessageId, body, listingId.toLowerCase());
  }

  private async sendMessage(actorId: string, conversationId: string, clientMessageId: string, rawBody: string, listingId?: string) {
    if (typeof rawBody !== 'string') throw new BadRequestException('Invalid message body');
    const body = rawBody.trim();
    if ((!listingId && !body) || Array.from(body).length > 2000 || body.includes('\u0000')) {
      throw new BadRequestException('Message must contain 1–2000 valid characters');
    }
    const key = clientMessageId.toLowerCase();
    let recipients: string[] = [];
    const result = await this.prisma.$transaction(async tx => {
      const where = membership(actorId, conversationId);
      const select = { participantOneId: true, participantTwoId: true, blockedByOne: true, blockedByTwo: true } as const;
      const pair = await tx.conversation.findFirst({ where, select });
      if (!pair) throw new NotFoundException('Conversation not found');

      // Use the same user lock order as conversation creation and account deletion.
      const ids = [pair.participantOneId, pair.participantTwoId].sort();
      for (const id of ids) {
        await tx.$queryRaw`SELECT "id" FROM "User" WHERE "id" = ${id}::uuid FOR UPDATE`;
      }
      const conversation = await tx.conversation.findFirst({ where, select });
      if (!conversation) throw new NotFoundException('Conversation not found');
      const users = await tx.user.findMany({
        where: { id: { in: ids } },
        select: { id: true, status: true, emailVerifiedAt: true },
      });
      if (users.length !== 2 || users.some(user => user.status !== 'ACTIVE' || !user.emailVerifiedAt)) {
        throw new ForbiddenException('Messaging is unavailable for this conversation');
      }

      const identity = { conversationId, senderId: actorId, clientMessageId: key };
      const existing = await tx.message.findUnique({
        where: { conversationId_senderId_clientMessageId: identity },
        select: sharedMessageSelect,
      });
      const type = listingId ? 'LISTING' : 'TEXT';
      if (existing) {
        if (existing.type !== type || existing.body !== body ||
            (listingId !== undefined && existing.listingId !== listingId)) {
          throw new ConflictException('Message ID was already used for a different message');
        }
        return (await this.presentMessages([existing], tx))[0];
      }

      if (conversation.blockedByOne || conversation.blockedByTwo) throw new ForbiddenException('Messaging is blocked for this conversation');
      if (listingId) {
        // Serialize against moderation, sale and deletion of the referenced listing.
        await tx.$queryRaw`SELECT "id" FROM "MarketplaceListing" WHERE "id" = ${listingId}::uuid FOR SHARE`;
        const listing = await tx.marketplaceListing.findFirst({
          where: { id: listingId, ...publicListing }, select: { id: true },
        });
        if (!listing) throw new NotFoundException('Listing not available');
      }
      const now = new Date();
      const message = await tx.message.create({
        data: { ...identity, type, body, createdAt: now, ...(listingId ? { listingId } : {}) },
        select: sharedMessageSelect,
      });
      // A failed conversation update also rolls back the message.
      await tx.conversation.update({
        where: { id: conversationId }, data: { updatedAt: now },
      });
      recipients = ids;
      return (await this.presentMessages([message], tx))[0];
    }, { isolationLevel: 'ReadCommitted' });
    if (recipients.length) this.realtime?.changed(recipients, conversationId, recipients.find(id => id !== actorId));
    return result;
  }

  // Resolve currently public cards in a single bounded query per page.
  // Never return a private or deleted listing's ID, title, price or images.
  private async presentMessages(rows: StoredMessage[], db: Pick<Prisma.TransactionClient, 'marketplaceListing'> = this.prisma) {
    const ids = [...new Set(rows.flatMap(row => row.type === 'LISTING' && row.listingId ? [row.listingId] : []))];
    const listings = ids.length ? await db.marketplaceListing.findMany({
      where: { id: { in: ids }, ...publicListing },
      select: { id: true, title: true, priceIls: true, imageFiles: true },
    }) : [];
    const cards = new Map(listings.map(row => [row.id, {
      id: row.id, title: row.title, priceIls: row.priceIls.toString(),
      imageUrl: row.imageFiles[0] ? '/marketplace/' + row.id + '/images/' + row.imageFiles[0] : null,
    }]));
    return rows.map(({ listingId, ...row }) => row.type === 'LISTING'
      ? { ...row, listing: listingId ? cards.get(listingId) ?? null : null }
      : row);
  }

  async getMessages(actorId: string, conversationId: string, limit = 30, before?: string) {
    if (!Number.isInteger(limit) || limit < 1 || limit > 100) {
      throw new BadRequestException('Invalid page size');
    }
    const where = membership(actorId, conversationId);
    if (!await this.prisma.conversation.findFirst({ where, select: { id: true } })) {
      throw new NotFoundException('Conversation not found');
    }
    // Validate that the cursor belongs to this conversation before using it.
    const scope = { conversationId, conversation: { is: where } };
    const cursor = before ? await this.prisma.message.findFirst({
      where: { ...scope, id: before }, select: { id: true, createdAt: true },
    }) : null;
    if (before && !cursor) throw new BadRequestException('Invalid message cursor');
    const rows = await this.prisma.message.findMany({
      where: {
        ...scope,
        ...(cursor ? { OR: [
          { createdAt: { lt: cursor.createdAt } },
          { createdAt: cursor.createdAt, id: { lt: cursor.id } },
        ] } : {}),
      },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
      take: limit + 1,
      select: sharedMessageSelect,
    });
    const hasMore = rows.length > limit;
    const messages = await this.presentMessages(rows.slice(0, limit));
    return { messages, hasMore, nextCursor: hasMore ? messages[messages.length - 1].id : null };
  }

  async getInbox(actorId: string, limit = 30, before?: string) {
    if (!Number.isInteger(limit) || limit < 1 || limit > 100) {
      throw new BadRequestException('Invalid page size');
    }
    const scope = {
      OR: [{ participantOneId: actorId }, { participantTwoId: actorId }],
      messages: { some: {} },
    };
    const cursor = before ? await this.prisma.conversation.findFirst({
      where: { ...scope, id: before }, select: { id: true, updatedAt: true },
    }) : null;
    if (before && !cursor) throw new BadRequestException('Invalid conversation cursor');
    const rows = await this.prisma.conversation.findMany({
      where: {
        ...scope,
        ...(cursor ? { AND: [{ OR: [
          { updatedAt: { lt: cursor.updatedAt } },
          { updatedAt: cursor.updatedAt, id: { lt: cursor.id } },
        ] }] } : {}),
      },
      orderBy: [{ updatedAt: 'desc' }, { id: 'desc' }],
      take: limit + 1,
      select: {
        ...conversationSelect,
        messages: { take: 1, orderBy: [{ createdAt: 'desc' }, { id: 'desc' }], select: sharedMessageSelect },
        _count: { select: { messages: { where: { senderId: { not: actorId }, readAt: null } } } },
      },
    });
    const hasMore = rows.length > limit;
    const page = rows.slice(0, limit);
    const previews = await this.presentMessages(page.flatMap(row => row.messages));
    const byId = new Map(previews.map(message => [message.id, message]));
    const conversations = page.map(({ messages, _count, ...conversation }) => ({
      ...presentConversation(conversation),
      lastMessage: messages[0] ? byId.get(messages[0].id) ?? null : null,
      unreadCount: _count.messages,
    }));
    return { conversations, hasMore, nextCursor: hasMore ? conversations[conversations.length - 1].id : null };
  }

  async getUnreadCount(actorId: string) {
    const unreadCount = await this.prisma.message.count({
      where: {
        senderId: { not: actorId }, readAt: null,
        conversation: { is: { OR: [{ participantOneId: actorId }, { participantTwoId: actorId }] } },
      },
    });
    return { unreadCount };
  }

  async markRead(actorId: string, conversationId: string, messageIds: string[]) {
    // Explicit IDs prevent acknowledging new messages that arrive after the client loaded history.
    const ids = [...new Set(messageIds.map(id => id.toLowerCase()))];
    if (!ids.length || ids.length > 100) throw new BadRequestException('Invalid message selection');
    let recipients: string[] = [];
    const response = await this.prisma.$transaction(async tx => {
      const where = membership(actorId, conversationId);
      const pair = await tx.conversation.findFirst({ where, select: { id: true, participantOneId: true, participantTwoId: true } });
      if (!pair) {
        throw new NotFoundException('Conversation not found');
      }
      const result = await tx.message.updateMany({
        where: {
          conversationId, conversation: { is: where }, id: { in: ids },
          senderId: { not: actorId }, readAt: null,
        },
        data: { readAt: new Date() },
      });
      if (result.count) recipients = [pair.participantOneId, pair.participantTwoId];
      return { updatedCount: result.count };
    }, { isolationLevel: 'ReadCommitted' });
    if (recipients.length) this.realtime?.changed(recipients, conversationId);
    return response;
  }

  async safety(actorId: string, conversationId: string) {
    const pair = await this.prisma.conversation.findFirst({ where: membership(actorId, conversationId),
      select: { participantOneId: true, blockedByOne: true, blockedByTwo: true } });
    if (!pair) throw new NotFoundException('Conversation not found');
    return { blocked: pair.blockedByOne || pair.blockedByTwo,
      blockedByMe: pair.participantOneId === actorId ? pair.blockedByOne : pair.blockedByTwo };
  }

  async setBlock(actorId: string, conversationId: string, blocked: boolean) {
    const pair = await this.prisma.$transaction(async tx => {
      const where = membership(actorId, conversationId);
      const select = { participantOneId: true, participantTwoId: true, updatedAt: true } as const;
      const initial = await tx.conversation.findFirst({ where, select });
      if (!initial) throw new NotFoundException('Conversation not found');
      for (const id of [initial.participantOneId, initial.participantTwoId].sort()) {
        await tx.$queryRaw`SELECT "id" FROM "User" WHERE "id" = ${id}::uuid FOR UPDATE`;
      }
      const current = await tx.conversation.findFirst({ where, select });
      if (!current) throw new NotFoundException('Conversation not found');
      const actor = await tx.user.findUnique({ where: { id: actorId },
        select: { status: true, emailVerifiedAt: true } });
      if (!actor || actor.status !== 'ACTIVE' || !actor.emailVerifiedAt) {
        throw new ForbiddenException('Messaging unavailable');
      }
      return tx.conversation.update({ where: { id: conversationId },
        data: { ...(current.participantOneId === actorId ? { blockedByOne: blocked } : { blockedByTwo: blocked }),
          updatedAt: current.updatedAt },
        select: { participantOneId: true, participantTwoId: true, blockedByOne: true, blockedByTwo: true } });
    }, { isolationLevel: 'ReadCommitted' });
    this.realtime?.changed([pair.participantOneId, pair.participantTwoId], conversationId);
    return { blocked: pair.blockedByOne || pair.blockedByTwo, blockedByMe: blocked };
  }

  async report(actorId: string, conversationId: string, reason: string, detail: string) {
    const pair = await this.prisma.conversation.findFirst({ where: membership(actorId, conversationId),
      select: { participantOneId: true, participantTwoId: true } });
    if (!pair) throw new NotFoundException('Conversation not found');
    if (!['SPAM', 'HARASSMENT', 'FRAUD', 'OTHER'].includes(reason) || detail.includes('\u0000')) {
      throw new BadRequestException('Invalid report');
    }
    const reportedId = pair.participantOneId === actorId ? pair.participantTwoId : pair.participantOneId;
    const row = await this.prisma.chatReport.upsert({
      where: { conversationId_reporterId: { conversationId, reporterId: actorId } },
      create: { conversationId, reporterId: actorId, reportedId, reason, detail: detail.trim() },
      update: {}, select: { id: true, createdAt: true, resolvedAt: true },
    });
    return row;
  }

  private requireModerator(role: string) {
    if (role !== 'ADMIN' && role !== 'OWNER') throw new ForbiddenException('Moderator required');
  }

  async reports(role: string) {
    this.requireModerator(role);
    const rows = await this.prisma.chatReport.findMany({
      where: { resolvedAt: null }, orderBy: [{ createdAt: 'asc' }, { id: 'asc' }], take: 50,
      select: { id: true, reporterId: true, reportedId: true, reason: true, detail: true, createdAt: true },
    });
    const ids = [...new Set(rows.flatMap(row => [row.reporterId, row.reportedId]))];
    const users = await this.prisma.user.findMany({ where: { id: { in: ids } }, select: { id: true, name: true } });
    const names = new Map(users.map(user => [user.id, user.name]));
    return { items: rows.map(row => ({ ...row, reporterName: names.get(row.reporterId), reportedName: names.get(row.reportedId) })) };
  }

  async resolveReport(actorId: string, role: string, id: string) {
    this.requireModerator(role);
    const result = await this.prisma.chatReport.updateMany({ where: { id, resolvedAt: null },
      data: { resolvedAt: new Date(), resolvedBy: actorId } });
    return { updatedCount: result.count };
  }

  async notifications(actorId: string) {
    const rows = await this.prisma.message.findMany({
      where: { senderId: { not: actorId },
        conversation: { is: { OR: [{ participantOneId: actorId }, { participantTwoId: actorId }] } } },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }], take: 50,
      select: { id: true, conversationId: true, createdAt: true, readAt: true, sender: { select: publicParticipant } },
    });
    return { items: rows.map(row => ({ id: row.id, conversationId: row.conversationId,
      createdAt: row.createdAt, readAt: row.readAt, sender: presentParticipant(row.sender) })) };
  }

  async shareableListings(rawQuery: string) {
    const query = rawQuery.trim();
    const literal = query.replace(/[\\%_]/g, '\\$&');
    const rows = await this.prisma.marketplaceListing.findMany({
      where: { ...publicListing, ...(query ? { title: { contains: literal, mode: 'insensitive' } } : {}) },
      orderBy: [{ createdAt: 'desc' }, { id: 'desc' }], take: 30,
      select: { id: true, title: true, priceIls: true, imageFiles: true },
    });
    return { items: rows.map(row => ({ id: row.id, title: row.title, priceIls: row.priceIls.toString(),
      imageUrl: row.imageFiles[0] ? '/marketplace/' + row.id + '/images/' + row.imageFiles[0] : null })) };
  }
}
