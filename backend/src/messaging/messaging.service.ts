import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../prisma/prisma.service.js';

const publicParticipant = { id: true, name: true } as const;
const conversationSelect = {
  id: true,
  createdAt: true,
  updatedAt: true,
  participantOne: { select: publicParticipant },
  participantTwo: { select: publicParticipant },
} as const;

@Injectable()
export class MessagingService {
  constructor(private readonly prisma: PrismaService) {}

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
      if (existing) return existing;
      return tx.conversation.create({
        data: pair,
        select: conversationSelect,
      });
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
    return conversation;
  }
}
