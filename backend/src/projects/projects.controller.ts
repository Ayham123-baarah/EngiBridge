import {
  Body, Controller, Get, Header, Param, ParseUUIDPipe, Patch, Post, Put, Query, Req, UseGuards,
} from '@nestjs/common';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { CreateProjectDto, EditProjectDto, ProjectListQuery, ProjectRevisionDto, SaveProjectDto } from './dto/project.dto.js';
import { ProjectsService } from './projects.service.js';

type AuthRequest = Request & { user: { sub: string; role: string } };

@Controller('projects')
export class ProjectsController {
  constructor(private readonly projects: ProjectsService) {}

  @Get('categories')
  async categories() { return { items: await this.projects.categories() }; }

  @Get('approved')
  @Header('Cache-Control', 'no-store')
  approved(@Query() query: ProjectListQuery) { return this.projects.approved(query); }

  @Get('by-owner/:ownerId')
  @Header('Cache-Control', 'no-store')
  byOwner(@Param('ownerId', ParseUUIDPipe) ownerId: string, @Query() query: ProjectListQuery) {
    return this.projects.approved(query, undefined, ownerId);
  }

  @Get('mine')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  mine(@Req() req: AuthRequest, @Query() query: ProjectListQuery) {
    return this.projects.mine(req.user.sub, query);
  }

  @Get('mine/:id')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  mineDetail(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.projects.mineDetail(id, req.user.sub);
  }

  @Get('saved')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  saved(@Req() req: AuthRequest, @Query() query: ProjectListQuery) {
    return this.projects.approved(query, req.user.sub);
  }

  @Get('saved/ids')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  savedIds(@Req() req: AuthRequest) {
    return this.projects.savedIds(req.user.sub);
  }

  @Put(':id/save')
  @UseGuards(JwtAuthGuard)
  save(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: SaveProjectDto) {
    return this.projects.setSaved(id, req.user.sub, body.saved);
  }

  @Get(':id')
  @Header('Cache-Control', 'no-store')
  detail(@Param('id', ParseUUIDPipe) id: string) { return this.projects.detail(id); }

  @Post()
  @UseGuards(JwtAuthGuard)
  create(@Req() req: AuthRequest, @Body() body: CreateProjectDto) {
    return this.projects.create(req.user.sub, body);
  }

  @Patch(':id')
  @UseGuards(JwtAuthGuard)
  edit(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: EditProjectDto) {
    return this.projects.edit(id, req.user.sub, body);
  }

  @Patch(':id/submit')
  @UseGuards(JwtAuthGuard)
  submit(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: ProjectRevisionDto) {
    return this.projects.submit(id, req.user.sub, body.revision);
  }

  @Patch(':id/archive')
  @UseGuards(JwtAuthGuard)
  archive(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: ProjectRevisionDto) {
    return this.projects.archive(id, req.user.sub, body.revision);
  }
}
