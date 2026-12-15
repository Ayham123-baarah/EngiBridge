import { PrismaService } from '../prisma/prisma.service.js';
import { audited } from '../admin/admin-audit.js';
import {
  BadRequestException, Body, Controller, Get, Header, Param, ParseUUIDPipe, Patch,
  Post, Req, StreamableFile, UploadedFiles, UseGuards, UseInterceptors, ValidationPipe,
} from '@nestjs/common';
import type { Request } from 'express';
import { FilesInterceptor } from '@nestjs/platform-express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { CreateListingDto } from './dto/create-listing.dto.js';
import { EditListingDto, ListingRevisionDto, ListingStockDto } from './dto/edit-listing.dto.js';
import { ReviewListingDto } from './dto/review-listing.dto.js';
import { MarketplaceService } from './marketplace.service.js';
import { MAX_IMAGES, MAX_BYTES, type ListingImageUpload } from './listing-images.js';

type AuthRequest = Request & { user: { sub: string; role: string } };

@Controller('marketplace')
export class MarketplaceController {
  constructor(private readonly marketplace: MarketplaceService, private readonly prisma: PrismaService) {}

  @Get('approved')
  async approved() { return { items: await this.marketplace.approved() }; }

  @UseGuards(JwtAuthGuard)
  @Get(':id/contact')
  @Header('Cache-Control', 'private, no-store')
  contact(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.marketplace.sellerContact(id, req.user.sub);
  }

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
  @Post('with-images')
  @UseInterceptors(FilesInterceptor('images', MAX_IMAGES, {
    limits: { files: MAX_IMAGES, fileSize: MAX_BYTES, fields: 1,
      fieldSize: 32768, parts: MAX_IMAGES + 2 },
  }))
  async createWithImages(
    @Req() req: AuthRequest,
    @Body('details') details: unknown,
    @UploadedFiles() files: ListingImageUpload[],
  ) {
    if (!Array.isArray(files) || !files.length || files.length > MAX_IMAGES) {
      throw new BadRequestException('Choose 1 to 5 images');
    }
    if (typeof details !== 'string') throw new BadRequestException('Listing details required');
    let parsed: unknown;
    try { parsed = JSON.parse(details); }
    catch { throw new BadRequestException('Invalid listing details'); }
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
      throw new BadRequestException('Invalid listing details');
    }
    const body = await new ValidationPipe({
      whitelist: true, forbidNonWhitelisted: true, transform: true,
    }).transform(parsed, { type: 'body', metatype: CreateListingDto }) as CreateListingDto;
    return this.marketplace.create(req.user.sub, body, files);
  }

  @UseGuards(JwtAuthGuard)
  @Patch(':id')
  edit(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string,
    @Body() body: EditListingDto) {
    return this.marketplace.edit(id, req.user.sub, body);
  }

  @UseGuards(JwtAuthGuard)
  @Patch(':id/with-images')
  @UseInterceptors(FilesInterceptor('images', MAX_IMAGES, {
    limits: { files: MAX_IMAGES, fileSize: MAX_BYTES, fields: 1,
      fieldSize: 32768, parts: MAX_IMAGES + 2 },
  }))
  async editWithImages(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string,
    @Body('details') details: unknown, @UploadedFiles() files: ListingImageUpload[]) {
    if (!Array.isArray(files) || !files.length || files.length > MAX_IMAGES) {
      throw new BadRequestException('Choose 1 to 5 images');
    }
    if (typeof details !== 'string') throw new BadRequestException('Listing details required');
    let parsed: unknown;
    try { parsed = JSON.parse(details); }
    catch { throw new BadRequestException('Invalid listing details'); }
    if (!parsed || typeof parsed !== 'object' || Array.isArray(parsed)) {
      throw new BadRequestException('Invalid listing details');
    }
    const body = await new ValidationPipe({
      whitelist: true, forbidNonWhitelisted: true, transform: true,
    }).transform(parsed, { type: 'body', metatype: EditListingDto }) as EditListingDto;
    return this.marketplace.edit(id, req.user.sub, body, files);
  }

  @UseGuards(JwtAuthGuard)
  @Patch(':id/stock')
  updateStock(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string,
    @Body() body: ListingStockDto) {
    return this.marketplace.updateStock(id,req.user.sub,body.revision,body.quantityAvailable);
  }

  @UseGuards(JwtAuthGuard)
  @Patch(':id/sold')
  markSold(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string,
    @Body() body: ListingRevisionDto) {
    return this.marketplace.markSold(id, req.user.sub, body.revision);
  }

  @UseGuards(JwtAuthGuard)
  @Patch(':id/archive')
  archive(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string,
    @Body() body: ListingRevisionDto) {
    return this.marketplace.archive(id, req.user.sub, body.revision);
  }

  @Get(':id/images/:filename')
  @Header('Cache-Control', 'no-store')
  @Header('X-Content-Type-Options', 'nosniff')
  async publicImage(@Param('id', ParseUUIDPipe) id: string, @Param('filename') filename: string) {
    return new StreamableFile(await this.marketplace.image(id, filename), { type: 'image/webp' });
  }

  @UseGuards(JwtAuthGuard)
  @Get(':id/private-images/:filename')
  @Header('Cache-Control', 'private, no-store')
  @Header('X-Content-Type-Options', 'nosniff')
  async privateImage(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string,
    @Param('filename') filename: string) {
    return new StreamableFile(await this.marketplace.image(id, filename, req.user), { type: 'image/webp' });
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
    return audited(this.prisma, req.user, body.status === 'APPROVED' ? 'listing.approved' : 'listing.rejected',
      tx => new MarketplaceService(tx).review(id, body), body.status === 'REJECTED' ? body.rejectionReason?.trim() ?? '' : '');
  }
}
