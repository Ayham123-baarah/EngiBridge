import { Body, Controller, Get, Header, Put, Req, UseGuards } from '@nestjs/common';
import { IsBoolean, IsIn, IsNotEmpty, IsString, MaxLength } from 'class-validator';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { FavoritesService } from './favorites.service.js';

class SetFavoriteDto {
  @IsIn(['catalog', 'listing']) kind!: 'catalog' | 'listing';
  @IsString() @IsNotEmpty() @MaxLength(120) id!: string;
  @IsBoolean() saved!: boolean;
}
type AuthRequest = Request & { user: { sub: string } };

@Controller('favorites')
@UseGuards(JwtAuthGuard)
export class FavoritesController {
  constructor(private readonly favorites: FavoritesService) {}

  @Get()
  @Header('Cache-Control', 'private, no-store')
  async mine(@Req() req: AuthRequest) {
    return { items: await this.favorites.mine(req.user.sub) };
  }

  @Put()
  @Header('Cache-Control', 'private, no-store')
  set(@Req() req: AuthRequest, @Body() body: SetFavoriteDto) {
    return this.favorites.set(req.user.sub, body.kind, body.id, body.saved);
  }
}
