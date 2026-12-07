import { Controller, Get, Header, Req, Query, UseGuards, ForbiddenException, BadRequestException } from '@nestjs/common';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { Role, Prisma } from '../generated/prisma/client.js';
import type { AdminAuditEvent } from '../generated/prisma/client.js';

const actions = ['listing.approved', 'listing.rejected', 'project.approved', 'project.rejected', 'project.archived', 'user.role', 'user.status', 'user.deleted', 'user.self_deleted',
  'category.created', 'category.updated', 'category.deleted', 'subcategory.created',
  'subcategory.updated', 'subcategory.deleted', 'component.created', 'component.updated', 'component.deleted'];

@UseGuards(JwtAuthGuard)
@Controller('administration')
export class AdminController {
  constructor(private readonly prisma: PrismaService) {}

  private requireAdmin(role: string) {
    if (role !== Role.ADMIN && role !== Role.OWNER) throw new ForbiddenException('Insufficient permissions');
  }

  @Get('taxonomy-counts')
  @Header('Cache-Control', 'private, no-store')
  async taxonomyCounts(@Req() req: Request & { user: { role: string } }) {
    this.requireAdmin(req.user.role);
    const [categories, subcategories] = await Promise.all([
      this.prisma.catalogCategory.findMany({ select: { id: true, _count: { select: { listings: true } } } }),
      this.prisma.catalogSubcategory.findMany({ select: { id: true, _count: { select: { listings: true } } } }),
    ]);
    return { categories, subcategories };
  }

  @Get('audit')
  @Header('Cache-Control', 'private, no-store')
  async audit(@Req() req: Request & { user: { role: string } },
    @Query('kind') kind?: string, @Query('page') page?: string,
    @Query('q') q?: string, @Query('action') action?: string,
    @Query('actor') actor?: string, @Query('from') from?: string, @Query('to') to?: string) {
    this.requireAdmin(req.user.role);
    const index = Number(page ?? '0');
    if (!Number.isSafeInteger(index) || index < 0 || index > 10000 ||
        (kind !== undefined && kind !== 'review') ||
        [q, action, actor, from, to].some(v => v !== undefined && typeof v !== 'string') ||
        (q?.length ?? 0) > 200 || (actor?.length ?? 0) > 200 ||
        (action !== undefined && !actions.includes(action))) throw new BadRequestException('Invalid audit query');
    const start = from === undefined ? null : new Date(from);
    const end = to === undefined ? null : new Date(to);
    if ((start && !Number.isFinite(start.getTime())) || (end && !Number.isFinite(end.getTime())) ||
        (start && end && start >= end)) throw new BadRequestException('Invalid audit date range');

    // Use the recorded name for new events. Older records fall back to the current
    // target name when still present. All user inputs are bound SQL parameters.
    const clauses: Prisma.Sql[] = [Prisma.sql`TRUE`];
    if (kind === 'review') clauses.push(Prisma.sql`a.action IN ('listing.approved', 'listing.rejected', 'project.approved', 'project.rejected')`);
    if (action) clauses.push(Prisma.sql`a.action = ${action}`);
    if (actor) clauses.push(Prisma.sql`strpos(lower(coalesce(u.name, '')), lower(${actor})) > 0 OR a."actorId"::text = ${actor}`);
    if (start) clauses.push(Prisma.sql`a."createdAt" >= ${start}`);
    if (end) clauses.push(Prisma.sql`a."createdAt" < ${end}`);
    const target = Prisma.sql`coalesce(a."targetName", l.title, tu.name, c.name, cg.name, sc.name)`;
    if (q?.trim()) clauses.push(Prisma.sql`strpos(lower(concat_ws(' ', a."targetId", ${target}, u.name, a."actorRole", a.detail, replace(a.action, '.', ' '))), lower(${q.trim()})) > 0`);
    const where = Prisma.join(clauses.map(clause => Prisma.sql`(${clause})`), ' AND ');
    const rows = await this.prisma.$queryRaw<(AdminAuditEvent & { actorName: string; targetName: string | null })[]>`
      SELECT a.*, coalesce(u.name, 'Former account') AS "actorName", ${target} AS "targetName"
      FROM "AdminAuditEvent" a
      LEFT JOIN "User" u ON u.id = a."actorId"
      LEFT JOIN "MarketplaceListing" l ON a.action LIKE 'listing.%' AND l.id::text = a."targetId"
      LEFT JOIN "User" tu ON a.action LIKE 'user.%' AND tu.id::text = a."targetId"
      LEFT JOIN "CatalogComponent" c ON a.action LIKE 'component.%' AND c.id = a."targetId"
      LEFT JOIN "CatalogCategory" cg ON a.action LIKE 'category.%' AND cg.id::text = a."targetId"
      LEFT JOIN "CatalogSubcategory" sc ON a.action LIKE 'subcategory.%' AND sc.id::text = a."targetId"
      WHERE ${where}
      ORDER BY a."createdAt" DESC, a.id DESC OFFSET ${index * 50} LIMIT 51
    `;
    return { items: rows.slice(0, 50), hasMore: rows.length > 50 };
  }
}
