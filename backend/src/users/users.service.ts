import {
  BadRequestException,
  ForbiddenException,
  Inject, Injectable,
  NotFoundException,
} from '@nestjs/common';
import { AccountStatus, Role } from '../generated/prisma/client.js';
import type { Prisma } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';

@Injectable()
export class UsersService {
  constructor(@Inject(PrismaService) private readonly prisma: Prisma.TransactionClient) {}

  private readonly safeFields = {
    id: true,
    name: true,
    email: true,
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
    return this.prisma.user.update({
      where: { id },
      data: { status },
      select: this.safeFields,
    });
  }
}
