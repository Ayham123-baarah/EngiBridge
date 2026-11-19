import {
  Body, Controller, Get, Param, ParseUUIDPipe, Patch,
  Post, Req, UseGuards,
} from '@nestjs/common';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { CreateListingDto } from './dto/create-listing.dto.js';
import { ReviewListingDto } from './dto/review-listing.dto.js';
import { MarketplaceService } from './marketplace.service.js';

type AuthRequest = Request & { user: { sub: string; role: string } };

@Controller('marketplace')
export class MarketplaceController {
  constructor(private readonly marketplace: MarketplaceService) {}

  @Get('approved')
  async approved() { return { items: await this.marketplace.approved() }; }

  @UseGuards(JwtAuthGuard)
  @Get('mine')
  async mine(@Req() req: AuthRequest) {
    return { items: await this.marketplace.mine(req.user.sub) };
  }

  @UseGuards(JwtAuthGuard)
  @Post()
  create(@Req() req: AuthRequest, @Body() body: CreateListingDto) {
    return this.marketplace.create(req.user.sub, body);
  }

  @UseGuards(JwtAuthGuard)
  @Get('pending')
  async pending(@Req() req: AuthRequest) {
    this.marketplace.requireModerator(req.user.role);
    return { items: await this.marketplace.pending() };
  }

  @UseGuards(JwtAuthGuard)
  @Patch(':id/review')
  review(@Req() req: AuthRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: ReviewListingDto) {
    this.marketplace.requireModerator(req.user.role);
    return this.marketplace.review(id, body);
  }
}
