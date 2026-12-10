import {
  Body, Controller, Delete, Get, Header, Param, ParseUUIDPipe, Patch, Post, Query, Req,
  StreamableFile, UploadedFile, UseGuards, UseInterceptors,
} from '@nestjs/common';
import type { Request } from 'express';
import { FileInterceptor } from '@nestjs/platform-express';
import { JwtAuthGuard } from './guards/jwt-auth/jwt-auth.guard.js';
import { ProfileIdentityService } from './profile-identity.service.js';
import { ProfileIdentityDto } from './dto/profile-identity.dto.js';
import type { ListingImageUpload } from '../marketplace/listing-images.js';
import { RecipientSearchDto } from '../messaging/dto/recipient-search.dto.js';
import { PROFILE_MAX_BYTES } from './profile-images.js';

type AuthRequest = Request & { user: { sub: string } };

@Controller('profiles')
export class ProfileIdentityController {
  constructor(private readonly profiles: ProfileIdentityService) {}

  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'no-store')
  @Get('search')
  search(@Req() req: AuthRequest, @Query() query: RecipientSearchDto) {
    return this.profiles.search(req.user.sub, query.q);
  }

  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'no-store')
  @Get('me')
  me(@Req() req: AuthRequest) { return this.profiles.profile(req.user.sub); }

  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'no-store')
  @Patch('me')
  update(@Req() req: AuthRequest, @Body() body: ProfileIdentityDto) {
    return this.profiles.update(req.user.sub, body);
  }

  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'no-store')
  @Post('me/photos/:kind')
  @UseInterceptors(FileInterceptor('photo', { limits: { fileSize: PROFILE_MAX_BYTES, files: 1, fields: 0, parts: 2 } }))
  upload(@Req() req: AuthRequest, @Param('kind') kind: string, @UploadedFile() file: ListingImageUpload) {
    return this.profiles.savePhoto(req.user.sub, kind, file);
  }

  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'no-store')
  @Delete('me/photos/:kind')
  remove(@Req() req: AuthRequest, @Param('kind') kind: string) {
    return this.profiles.deletePhoto(req.user.sub, kind);
  }

  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'no-store')
  @Get(':id/contact')
  contact(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.profiles.contact(id, req.user.sub);
  }

  @Header('Cache-Control', 'no-store')
  @Get(':id/photos/:kind/:version')
  @Header('X-Content-Type-Options', 'nosniff')
  async photo(@Param('id', ParseUUIDPipe) id: string, @Param('kind') kind: string,
    @Param('version', ParseUUIDPipe) version: string) {
    return new StreamableFile(await this.profiles.photo(id, kind, version), { type: 'image/webp' });
  }

  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'no-store')
  @Get(':id')
  view(@Param('id', ParseUUIDPipe) id: string) { return this.profiles.publicProfile(id); }
}
