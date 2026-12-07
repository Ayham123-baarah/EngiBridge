import {
  BadRequestException, Body, Controller, Get, Header, Param, ParseUUIDPipe,
  Patch, Post, Req, StreamableFile, UploadedFile, UseGuards, UseInterceptors, ValidationPipe,
} from '@nestjs/common';
import type { Request } from 'express';
import { FileInterceptor } from '@nestjs/platform-express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { MAX_BYTES, type ListingImageUpload } from '../marketplace/listing-images.js';
import { ProjectRevisionDto } from './dto/project.dto.js';
import { ProjectImagesService } from './project-images.service.js';

type AuthRequest = Request & { user: { sub: string; role: string } };

@Controller('projects')
export class ProjectImagesController {
  constructor(private readonly images: ProjectImagesService) {}

  @Get(':id/images')
  @Header('Cache-Control', 'no-store')
  list(@Param('id', ParseUUIDPipe) id: string) { return this.images.list(id); }

  @Get(':id/private-images')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  privateList(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.images.list(id, req.user);
  }

  @Get(':id/images/:imageId')
  @Header('Cache-Control', 'no-store')
  @Header('X-Content-Type-Options', 'nosniff')
  async image(@Param('id', ParseUUIDPipe) id: string, @Param('imageId', ParseUUIDPipe) imageId: string) {
    return new StreamableFile(await this.images.image(id, imageId), { type: 'image/webp' });
  }

  @Get(':id/private-images/:imageId')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  @Header('X-Content-Type-Options', 'nosniff')
  async privateImage(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string,
    @Param('imageId', ParseUUIDPipe) imageId: string) {
    return new StreamableFile(await this.images.image(id, imageId, req.user), { type: 'image/webp' });
  }

  @Post(':id/images')
  @UseGuards(JwtAuthGuard)
  @UseInterceptors(FileInterceptor('image', {
    limits: { files: 1, fileSize: MAX_BYTES, fields: 1, fieldSize: 32, parts: 3 },
  }))
  async add(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string,
    @Body('revision') raw: unknown, @UploadedFile() file?: ListingImageUpload) {
    if (!file) throw new BadRequestException('Choose a project image');
    if (typeof raw !== 'string' || !/^\d{1,10}$/.test(raw)) throw new BadRequestException('Valid revision required');
    const body = await new ValidationPipe({ transform: true, whitelist: true, forbidNonWhitelisted: true })
      .transform({ revision: Number(raw) }, { type: 'body', metatype: ProjectRevisionDto }) as ProjectRevisionDto;
    return this.images.add(id, req.user.sub, body.revision, file);
  }

  @Patch(':id/images/:imageId/cover')
  @UseGuards(JwtAuthGuard)
  cover(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string,
    @Param('imageId', ParseUUIDPipe) imageId: string, @Body() body: ProjectRevisionDto) {
    return this.images.cover(id, imageId, req.user.sub, body.revision);
  }

  @Patch(':id/images/:imageId/remove')
  @UseGuards(JwtAuthGuard)
  remove(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string,
    @Param('imageId', ParseUUIDPipe) imageId: string, @Body() body: ProjectRevisionDto) {
    return this.images.remove(id, imageId, req.user.sub, body.revision);
  }
}
