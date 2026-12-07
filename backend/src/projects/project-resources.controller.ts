import {
  BadRequestException, Body, Controller, Get, Header, Param, ParseUUIDPipe, Patch, Post,
  Req, Res, StreamableFile, UploadedFile, UseGuards, UseInterceptors, ValidationPipe,
} from '@nestjs/common';
import type { Request, Response } from 'express';
import { FileInterceptor } from '@nestjs/platform-express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { ProjectRevisionDto } from './dto/project.dto.js';
import { AddResourceLinkDto, AddYouTubeDto, UploadPdfDto } from './dto/project-resources.dto.js';
import { MAX_PDF_BYTES, MAX_VIDEO_BYTES } from './project-resource-storage.js';
import { ProjectResourcesService } from './project-resources.service.js';

type AuthRequest = Request & { user: { sub: string; role: string } };
type Upload = { buffer: Buffer };
const pipe = new ValidationPipe({ transform: true, whitelist: true, forbidNonWhitelisted: true });
function revision(raw: unknown) {
  if (typeof raw !== 'string' || !/^\d{1,10}$/.test(raw)) throw new BadRequestException('Valid revision required');
  const number = Number(raw);
  if (number > 2147483646) throw new BadRequestException('Valid revision required');
  return number;
}

@Controller('projects')
export class ProjectResourcesController {
  constructor(private readonly resources: ProjectResourcesService) {}

  @Get(':id/resources')
  @Header('Cache-Control', 'no-store')
  list(@Param('id', ParseUUIDPipe) id: string) { return this.resources.list(id); }

  @Get(':id/private-resources')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  privateList(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string) { return this.resources.list(id, req.user); }

  @Post(':id/videos/youtube')
  @UseGuards(JwtAuthGuard)
  youtube(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: AddYouTubeDto) {
    return this.resources.addYouTube(id, req.user.sub, body.revision, body.url);
  }

  @Post(':id/resources/link')
  @UseGuards(JwtAuthGuard)
  link(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: AddResourceLinkDto) {
    return this.resources.addLink(id, req.user.sub, body);
  }

  @Post(':id/videos/upload')
  @UseGuards(JwtAuthGuard)
  @UseInterceptors(FileInterceptor('file', { limits: { files: 1, fileSize: MAX_VIDEO_BYTES, fields: 1, fieldSize: 32, parts: 3 } }))
  video(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body('revision') raw: unknown, @UploadedFile() file?: Upload) {
    if (!file) throw new BadRequestException('Choose a video');
    return this.resources.addVideo(id, req.user.sub, revision(raw), file.buffer);
  }

  @Post(':id/resources/pdf')
  @UseGuards(JwtAuthGuard)
  @UseInterceptors(FileInterceptor('file', { limits: { files: 1, fileSize: MAX_PDF_BYTES, fields: 3, fieldSize: 1024, parts: 5 } }))
  async pdf(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() fields: Record<string, unknown>, @UploadedFile() file?: Upload) {
    if (!file) throw new BadRequestException('Choose a PDF');
    const body = await pipe.transform({ ...fields, revision: revision(fields.revision) }, { type: 'body', metatype: UploadPdfDto }) as UploadPdfDto;
    return this.resources.addPdf(id, req.user.sub, body, file.buffer);
  }

  @Patch(':id/videos/:itemId/remove')
  @UseGuards(JwtAuthGuard)
  removeVideo(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Param('itemId', ParseUUIDPipe) itemId: string, @Body() body: ProjectRevisionDto) {
    return this.resources.remove(id, itemId, req.user.sub, body.revision, 'videos');
  }

  @Patch(':id/resources/:itemId/remove')
  @UseGuards(JwtAuthGuard)
  removeResource(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Param('itemId', ParseUUIDPipe) itemId: string, @Body() body: ProjectRevisionDto) {
    return this.resources.remove(id, itemId, req.user.sub, body.revision, 'resources');
  }

  private async download(id: string, itemId: string, kind: 'videos' | 'resources', req: Request, res: Response, actor?: AuthRequest['user']) {
    const file = await this.resources.file(id, itemId, kind, actor);
    res.setHeader('Cache-Control', actor ? 'private, no-store' : 'no-store');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    const type = kind === 'videos' ? 'video/mp4' : 'application/pdf';
    if (kind === 'resources') {
      return new StreamableFile(file.stream(), { type, length: file.size, disposition: 'attachment; filename="project-resource.pdf"' });
    }
    res.setHeader('Accept-Ranges', 'bytes');
    const range = req.headers.range;
    if (range) {
      const match = /^bytes=(\d*)-(\d*)$/.exec(range);
      let start = 0, end = file.size - 1;
      if (match && (match[1] || match[2])) {
        if (!match[1]) start = Math.max(0, file.size - Number(match[2]));
        else {
          start = Number(match[1]);
          if (match[2]) end = Math.min(end, Number(match[2]));
        }
        if (Number.isSafeInteger(start) && Number.isSafeInteger(end) && start >= 0 && start <= end && start < file.size) {
          res.status(206);
          res.setHeader('Content-Range', 'bytes ' + start + '-' + end + '/' + file.size);
          return new StreamableFile(file.stream(start, end), { type, length: end - start + 1 });
        }
      }
      res.status(416);
      res.setHeader('Content-Range', 'bytes */' + file.size);
      return new StreamableFile(Buffer.alloc(0), { type, length: 0 });
    }
    return new StreamableFile(file.stream(), { type, length: file.size });
  }

  @Get(':id/videos/:itemId')
  videoFile(@Param('id', ParseUUIDPipe) id: string, @Param('itemId', ParseUUIDPipe) itemId: string, @Req() req: Request, @Res({ passthrough: true }) res: Response) {
    return this.download(id, itemId, 'videos', req, res);
  }

  @Get(':id/private-videos/:itemId')
  @UseGuards(JwtAuthGuard)
  privateVideo(@Param('id', ParseUUIDPipe) id: string, @Param('itemId', ParseUUIDPipe) itemId: string, @Req() req: AuthRequest, @Res({ passthrough: true }) res: Response) {
    return this.download(id, itemId, 'videos', req, res, req.user);
  }

  @Get(':id/resources/:itemId')
  resourceFile(@Param('id', ParseUUIDPipe) id: string, @Param('itemId', ParseUUIDPipe) itemId: string, @Req() req: Request, @Res({ passthrough: true }) res: Response) {
    return this.download(id, itemId, 'resources', req, res);
  }

  @Get(':id/private-resources/:itemId')
  @UseGuards(JwtAuthGuard)
  privateResource(@Param('id', ParseUUIDPipe) id: string, @Param('itemId', ParseUUIDPipe) itemId: string, @Req() req: AuthRequest, @Res({ passthrough: true }) res: Response) {
    return this.download(id, itemId, 'resources', req, res, req.user);
  }
}
