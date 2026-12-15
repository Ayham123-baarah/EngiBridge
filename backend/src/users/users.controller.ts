import { PrismaService } from '../prisma/prisma.service.js';
import { audited } from '../admin/admin-audit.js';
import {
  Body,
  Controller,
  ForbiddenException,
  Get,
  Header,
  Param,
  ParseUUIDPipe,
  Patch,
  Req,
  UseGuards,
} from '@nestjs/common';
import type { Request } from 'express';
import { Role } from '../generated/prisma/client.js';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { ChangeRoleDto } from './dto/change-role.dto.js';
import { ChangeStatusDto } from './dto/change-status.dto.js';
import { UsersService } from './users.service.js';

type AuthenticatedRequest = Request & {
  user: { sub: string; role: string };
};

@UseGuards(JwtAuthGuard)
@Controller('users')
export class UsersController {
  constructor(private readonly usersService: UsersService, private readonly prisma: PrismaService) {}

  @Get()
  @Header('Cache-Control', 'private, no-store')
  async getUsers(@Req() request: AuthenticatedRequest) {
    if (request.user.role !== Role.ADMIN && request.user.role !== Role.OWNER) {
      throw new ForbiddenException('Insufficient permissions');
    }
    return { items: await this.usersService.getUsers() };
  }

  @Get(':id/details')
  @Header('Cache-Control', 'private, no-store')
  async getDetails(@Req() request: AuthenticatedRequest, @Param('id', ParseUUIDPipe) id: string) {
    if (request.user.role !== Role.ADMIN && request.user.role !== Role.OWNER) {
      throw new ForbiddenException('Insufficient permissions');
    }
    return this.usersService.getDetails(id);
  }

  @Patch(':id/role')
  changeRole(
    @Req() request: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: ChangeRoleDto,
  ) {
    return audited(this.prisma, request.user, 'user.role', tx => new UsersService(tx).changeRole(request.user, id, body.role), body.role);
  }

  @Patch(':id/status')
  changeStatus(
    @Req() request: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: ChangeStatusDto,
  ) {
    return audited(this.prisma, request.user, 'user.status', tx => new UsersService(tx).changeStatus(request.user, id, body.status), body.status);
  }
}
