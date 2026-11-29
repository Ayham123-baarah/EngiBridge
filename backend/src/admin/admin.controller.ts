import { Controller, Get, Header, Req, Query, UseGuards, ForbiddenException, BadRequestException } from '@nestjs/common';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { Role } from '../generated/prisma/client.js';

@UseGuards(JwtAuthGuard)
@Controller('administration')
export class AdminController {
  constructor(private readonly prisma: PrismaService) {}
  @Get('audit')
  @Header('Cache-Control', 'private, no-store')
  async audit(@Req() req: Request & { user: { role: string } },
    @Query('kind') kind?: string, @Query('page') page?: string) {
    if (req.user.role !== Role.ADMIN && req.user.role !== Role.OWNER) {
      throw new ForbiddenException('Insufficient permissions');
    }
    const index = Number(page ?? '0');
    if (!Number.isSafeInteger(index) || index < 0 || index > 10000 ||
        (kind !== undefined && kind !== 'review')) throw new BadRequestException('Invalid audit query');
    const where = kind === 'review' ? { action: { in: ['listing.approved', 'listing.rejected'] } } : {};
    const rows = await this.prisma.adminAuditEvent.findMany({
      where, orderBy: [{ createdAt: 'desc' }, { id: 'desc' }], skip: index * 50, take: 51,
    });
    const items = rows.slice(0, 50);
    const actors = await this.prisma.user.findMany({
      where: { id: { in: [...new Set(items.map(row => row.actorId))] } },
      select: { id: true, name: true },
    });
    const names = new Map(actors.map(actor => [actor.id, actor.name]));
    return { items: items.map(row => ({ ...row, actorName: names.get(row.actorId) ?? 'Former account' })),
      hasMore: rows.length > 50 };
  }
}
