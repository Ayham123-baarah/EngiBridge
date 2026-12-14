import {
  Body, Controller, Get, Header, Param, ParseUUIDPipe, Patch, Query, Req, UseGuards,
} from '@nestjs/common';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { ArchiveProjectDto, ModerationListQuery, ReviewProjectDto, RestoreProjectDto } from './dto/project-moderation.dto.js';
import { ProjectModerationService } from './project-moderation.service.js';

type AuthRequest = Request & { user: { sub: string; role: string } };

@Controller('administration/projects')
@UseGuards(JwtAuthGuard)
export class ProjectModerationController {
  constructor(private readonly moderation: ProjectModerationService) {}

  @Get()
  @Header('Cache-Control', 'private, no-store')
  list(@Req() req: AuthRequest, @Query() query: ModerationListQuery) {
    return this.moderation.list(req.user, query);
  }

  @Get(':id')
  @Header('Cache-Control', 'private, no-store')
  detail(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.moderation.detail(req.user, id);
  }

  @Patch(':id/review')
  @Header('Cache-Control', 'private, no-store')
  review(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: ReviewProjectDto) {
    return this.moderation.review(req.user, id, body);
  }

  @Patch(':id/restore')
  @Header('Cache-Control', 'private, no-store')
  restore(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: RestoreProjectDto) {
    return this.moderation.restore(req.user, id, body);
  }

  @Patch(':id/archive')
  @Header('Cache-Control', 'private, no-store')
  archive(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: ArchiveProjectDto) {
    return this.moderation.archive(req.user, id, body);
  }
}
