import {
  BadRequestException,
  ForbiddenException,
  Inject, Injectable,
  NotFoundException,
} from '@nestjs/common';
import { AccountStatus, Role } from '../generated/prisma/client.js';
import type { Prisma } from '../generated/prisma/client.js';
import { cancelPendingForMember } from '../marketplace/order-reservations.js';
import { PrismaService } from '../prisma/prisma.service.js';

@Injectable()
export class UsersService {
  constructor(@Inject(PrismaService) private readonly prisma: Prisma.TransactionClient) {}

  private readonly safeFields = {
    id: true,
    name: true,
    email: true,
    username: true,
    emailVerifiedAt: true,
    role: true,
    status: true,
    createdAt: true,
  } as const;

  async getUsers() {
    const rows = await this.prisma.user.findMany({
      select: { ...this.safeFields, photos: { where: { kind: 'AVATAR' }, select: { version: true } } },
      orderBy: { createdAt: 'desc' },
    });
    return rows.map(({ photos, ...user }) => ({ ...user,
      avatarUrl: user.status === AccountStatus.ACTIVE && photos[0]
        ? `/profiles/${user.id}/photos/avatar/${photos[0].version}` : null,
    }));
  }

  async getDetails(id: string) {
    const user = await this.prisma.user.findUnique({
      where: { id },
      select: {
        ...this.safeFields, university: true, major: true,
        _count: { select: { listings: true, purchases: true, sales: true, hardwareProjects: true, communityPosts: true } },
        listings: { take: 10, orderBy: { createdAt: 'desc' }, select: {
          id: true, title: true, status: true, availability: true, createdAt: true,
        } },
        hardwareProjects: { take: 10, orderBy: { createdAt: 'desc' }, select: {
          id: true, title: true, status: true, archivedAt: true, createdAt: true,
        } },
        purchases: { take: 10, orderBy: { createdAt: 'desc' }, select: {
          id: true, title: true, status: true, quantity: true, totalPriceIls: true, createdAt: true,
        } },
        sales: { take: 10, orderBy: { createdAt: 'desc' }, select: {
          id: true, title: true, status: true, quantity: true, totalPriceIls: true, createdAt: true,
        } },
      },
    });
    if (!user) throw new NotFoundException('User not found');
    const [membershipCount, memberships, activity] = await Promise.all([
      this.prisma.projectMember.count({ where: { userId: id, status: 'ACCEPTED', project: { ownerId: { not: id } } } }),
      this.prisma.projectMember.findMany({
        where: { userId: id, status: 'ACCEPTED', project: { ownerId: { not: id } } },
        take: 10, orderBy: { createdAt: 'desc' },
        select: { project: { select: { id: true, title: true, status: true, archivedAt: true, createdAt: true } } },
      }),
      this.prisma.adminAuditEvent.findMany({
        where: { OR: [{ actorId: id }, { targetId: id, action: { startsWith: 'user.' } }] },
        orderBy: { createdAt: 'desc' }, take: 10,
        select: { id: true, action: true, actorRole: true, createdAt: true },
      }),
    ]);
    return { ...user, membershipCount, memberProjects: memberships.map(row => row.project), activity };
  }

  async changeRole(actor: { sub: string; role: string }, id: string, role: Role) {
    if (actor.role !== Role.OWNER) {
      throw new ForbiddenException('Only OWNER can assign roles');
    }
    const target = await this.prisma.user.findUnique({
      where: { id },
      select: { id: true, role: true },
    });
    if (!target) throw new NotFoundException('User not found');
    if (id === actor.sub) {
      throw new ForbiddenException('Cannot change your own role');
    }
    if (target.role === Role.OWNER) {
      throw new ForbiddenException('Cannot modify another owner account');
    }
    if (role === Role.OWNER) {
      throw new ForbiddenException('Cannot assign OWNER through the API');
    }
    if (role !== Role.ADMIN && role !== Role.USER) {
      throw new BadRequestException('Invalid role');
    }
    return this.prisma.user.update({
      where: { id },
      data: { role },
      select: this.safeFields,
    });
  }

  async changeStatus(
    actor: { sub: string; role: string },
    id: string,
    status: AccountStatus,
  ) {
    if (actor.role !== Role.OWNER && actor.role !== Role.ADMIN) {
      throw new ForbiddenException('Insufficient permissions');
    }
    const target = await this.prisma.user.findUnique({
      where: { id },
      select: { id: true, role: true },
    });
    if (!target) throw new NotFoundException('User not found');
    if (id === actor.sub) {
      throw new ForbiddenException('Cannot suspend your own account');
    }
    if (target.role === Role.OWNER || (actor.role === Role.ADMIN && target.role !== Role.USER)) {
      throw new ForbiddenException('Cannot change a privileged account');
    }
    const updated = await this.prisma.user.update({
      where: { id }, data: { status }, select: this.safeFields,
    });
    if (status === AccountStatus.SUSPENDED) {
      await cancelPendingForMember(this.prisma, id, actor.sub);
    }
    return updated;
  }
}
