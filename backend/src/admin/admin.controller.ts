import { Controller, Get, Header, Req, Query, UseGuards, ForbiddenException, BadRequestException, Body, Patch, Param, ParseUUIDPipe, NotFoundException } from '@nestjs/common';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { Role, Prisma } from '../generated/prisma/client.js';
import { cancelReservation } from '../marketplace/order-reservations.js';
import { audited } from './admin-audit.js';
import type { AdminAuditEvent } from '../generated/prisma/client.js';

const actions = ['listing.approved', 'listing.rejected', 'project.approved', 'project.rejected', 'project.archived', 'user.role', 'user.status', 'user.deleted', 'user.self_deleted', 'order.cancelled',
  'category.created', 'category.updated', 'category.deleted', 'subcategory.created',
  'subcategory.updated', 'subcategory.deleted', 'component.created', 'component.updated', 'component.deleted'];

@UseGuards(JwtAuthGuard)
@Controller('administration')
export class AdminController {
  constructor(private readonly prisma: PrismaService) {}

  private requireAdmin(role: string) {
    if (role !== Role.ADMIN && role !== Role.OWNER) throw new ForbiddenException('Insufficient permissions');
  }

  @Get('overview')
  @Header('Cache-Control', 'private, no-store')
  async overview(@Req() req: Request & { user: { role: string } }) {
    this.requireAdmin(req.user.role);
    const today = new Date();
    today.setUTCHours(0, 0, 0, 0);
    const start = new Date(today.getTime() - 89 * 86400000);
    const end = new Date(today.getTime() + 86400000);
    const [pendingProjects, contentReports, chatReports, orders, activeOrders, completedOrders,
      projects, listings, posts, userBaseline, catalogBaseline, userDays, catalogDays, recent] = await Promise.all([
      this.prisma.project.count({where:{status:'PENDING',archivedAt:null}}),
      this.prisma.communityReport.count({where:{resolvedAt:null}}),
      this.prisma.chatReport.count({where:{resolvedAt:null}}),
      this.prisma.marketplaceOrder.count(),
      this.prisma.marketplaceOrder.count({where:{status:{in:['PENDING','ACCEPTED']}}}),
      this.prisma.marketplaceOrder.count({where:{status:'COMPLETED'}}),
      this.prisma.project.count({where:{status:'APPROVED',archivedAt:null}}),
      this.prisma.marketplaceListing.count({where:{status:'APPROVED',availability:'AVAILABLE'}}),
      this.prisma.communityPost.count({where:{hiddenAt:null}}),
      this.prisma.user.count({where:{createdAt:{lt:start}}}),
      this.prisma.catalogComponent.count({where:{createdAt:{lt:start}}}),
      this.prisma.$queryRaw<{day:string;count:number}[]>(Prisma.sql`
        SELECT to_char("createdAt", 'YYYY-MM-DD') AS day, count(*)::int AS count FROM "User"
        WHERE "createdAt" >= ${start} AND "createdAt" < ${end} GROUP BY 1 ORDER BY 1`),
      this.prisma.$queryRaw<{day:string;count:number}[]>(Prisma.sql`
        SELECT to_char("createdAt", 'YYYY-MM-DD') AS day, count(*)::int AS count FROM "CatalogComponent"
        WHERE "createdAt" >= ${start} AND "createdAt" < ${end} GROUP BY 1 ORDER BY 1`),
      this.prisma.user.findMany({orderBy:{createdAt:'desc'},take:5,select:{id:true,name:true,createdAt:true}}),
    ]);
    const userCounts = new Map(userDays.map(row=>[row.day,row.count]));
    const catalogCounts = new Map(catalogDays.map(row=>[row.day,row.count]));
    let users = userBaseline, components = catalogBaseline;
    const history = Array.from({length:90},(_,i)=>{
      const day = new Date(start.getTime() + i * 86400000).toISOString().slice(0,10);
      users += userCounts.get(day) ?? 0;
      components += catalogCounts.get(day) ?? 0;
      return {day,users,components};
    });
    return {pendingProjects, reports:contentReports+chatReports, orders,activeOrders,completedOrders,
      projects,listings,posts,history,recent};
  }

  @Get('orders')
  @Header('Cache-Control', 'private, no-store')
  async orders(@Req() req: Request & { user: { role: string } },
    @Query('page') page?: string, @Query('status') status?: string, @Query('q') q?: string) {
    this.requireAdmin(req.user.role);
    const index = Number(page ?? '0');
    const states = ['PENDING','ACCEPTED','REJECTED','CANCELLED','COMPLETED'] as const;
    type State = typeof states[number];
    if (!Number.isSafeInteger(index) || index < 0 || index > 10000 ||
        (status !== undefined && status !== 'attention' && !states.includes(status as State)) ||
        (q !== undefined && (typeof q !== 'string' || q.length > 200))) {
      throw new BadRequestException('Invalid order query');
    }
    const stale = new Date(Date.now() - 72 * 3600000);
    const attention: Prisma.MarketplaceOrderWhereInput = {
      status: { in: ['PENDING','ACCEPTED'] },
      OR: [{ updatedAt: { lt: stale } }, { buyer: { is: { status: 'SUSPENDED' } } },
        { seller: { is: { status: 'SUSPENDED' } } }],
    };
    const filters: Prisma.MarketplaceOrderWhereInput[] = [];
    if (status === 'attention') filters.push(attention);
    else if (status) filters.push({ status: status as State });
    const query = q?.trim().replace(/^#/, '');
    if (query) {
      const literal = query.replace(/[\\%_]/g, '\\$&');
      const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(query);
      filters.push({ OR: [
        ...(uuid ? [{ id: query }] : []),
        { title: { contains: literal, mode: 'insensitive' } },
        { buyer: { is: { name: { contains: literal, mode: 'insensitive' } } } },
        { seller: { is: { name: { contains: literal, mode: 'insensitive' } } } },
      ] });
    }
    const where = { AND: filters };
    const select = { id: true, name: true, username: true, status: true } as const;
    const [rows, total, needsAttention] = await Promise.all([
      this.prisma.marketplaceOrder.findMany({ where, skip: index * 50, take: 50,
        orderBy: [{ createdAt: 'desc' }, { id: 'desc' }], include: { buyer: { select }, seller: { select } } }),
      this.prisma.marketplaceOrder.count({ where }),
      this.prisma.marketplaceOrder.count({ where: attention }),
    ]);
    return { items: rows.map(row => ({ ...row, requiresAttention:
      (row.status === 'PENDING' || row.status === 'ACCEPTED') &&
      (row.updatedAt < stale || row.buyer?.status === 'SUSPENDED' || row.seller?.status === 'SUSPENDED')
    })), total, needsAttention };
  }

  @Patch('orders/:id/cancel')
  async cancelOrder(@Req() req: Request & { user: { sub: string; role: string } },
    @Param('id', ParseUUIDPipe) id: string, @Body() body: { reason?: string }) {
    this.requireAdmin(req.user.role);
    const reason = typeof body?.reason === 'string' ? body.reason.trim() : '';
    if (reason.length < 5 || reason.length > 500) throw new BadRequestException('Provide a cancellation reason (5–500 characters)');
    return audited(this.prisma, req.user, 'order.cancelled', async tx => {
      const order = await tx.marketplaceOrder.findUnique({ where: { id } });
      if (!order) throw new NotFoundException('Order not found');
      if (order.buyerId === req.user.sub || order.sellerId === req.user.sub) {
        throw new ForbiddenException('Use your own order actions instead');
      }
      await cancelReservation(tx, order, req.user.sub);
      return tx.marketplaceOrder.findUniqueOrThrow({ where: { id } });
    }, reason);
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
