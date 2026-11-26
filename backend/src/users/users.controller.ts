import {
  Body,
  Controller,
  ForbiddenException,
  Get,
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
  constructor(private readonly usersService: UsersService) {}

  @Get()
  async getUsers(@Req() request: AuthenticatedRequest) {
    if (request.user.role !== Role.ADMIN && request.user.role !== Role.OWNER) {
      throw new ForbiddenException('Insufficient permissions');
    }
    return { items: await this.usersService.getUsers() };
  }

  @Patch(':id/role')
  changeRole(
    @Req() request: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: ChangeRoleDto,
  ) {
    return this.usersService.changeRole(request.user, id, body.role);
  }

  @Patch(':id/status')
  changeStatus(
    @Req() request: AuthenticatedRequest,
    @Param('id', ParseUUIDPipe) id: string,
    @Body() body: ChangeStatusDto,
  ) {
    return this.usersService.changeStatus(request.user, id, body.status);
  }
}
