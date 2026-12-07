import {
  Body, Controller, Get, Header, Param, ParseUUIDPipe, Patch, Req, UseGuards,
} from '@nestjs/common';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { ReplaceProjectComponentsDto } from './dto/project-components.dto.js';
import { ProjectComponentsService } from './project-components.service.js';

type AuthRequest = Request & { user: { sub: string; role: string } };

@Controller('projects')
export class ProjectComponentsController {
  constructor(private readonly components: ProjectComponentsService) {}

  @Get(':id/components')
  @Header('Cache-Control', 'no-store')
  publicComponents(@Param('id', ParseUUIDPipe) id: string) {
    return this.components.publicComponents(id);
  }

  @Get('mine/:id/components')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  mine(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.components.mine(id, req.user.sub);
  }

  @Patch(':id/components')
  @UseGuards(JwtAuthGuard)
  replace(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string,
    @Body() body: ReplaceProjectComponentsDto) {
    return this.components.replace(id, req.user.sub, body);
  }
}
