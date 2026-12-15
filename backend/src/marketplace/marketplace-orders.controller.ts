import { Body, Controller, Get, Header, Param, ParseUUIDPipe, Patch, Post, Req, UseGuards } from '@nestjs/common';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { CreateMarketplaceOrderDto, UpdateMarketplaceOrderDto } from './dto/marketplace-order.dto.js';
import { MarketplaceOrdersService } from './marketplace-orders.service.js';

type AuthRequest = Request & { user: { sub: string; role: string } };

@Controller('marketplace/orders')
@UseGuards(JwtAuthGuard)
export class MarketplaceOrdersController {
  constructor(private readonly orders: MarketplaceOrdersService) {}

  @Post()
  create(@Req() req: AuthRequest, @Body() body: CreateMarketplaceOrderDto) {
    return this.orders.create(req.user.sub, body);
  }

  @Get('mine')
  @Header('Cache-Control', 'private, no-store')
  async mine(@Req() req: AuthRequest) {
    return { items: await this.orders.list(req.user.sub, false) };
  }

  @Get('sales')
  @Header('Cache-Control', 'private, no-store')
  async sales(@Req() req: AuthRequest) {
    return { items: await this.orders.list(req.user.sub, true) };
  }

  @Patch(':id')
  update(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: UpdateMarketplaceOrderDto) {
    return this.orders.update(req.user.sub, id, body.action);
  }
}
