import {
  Controller,
  ForbiddenException,
  Get,
  Req,
  UseGuards,
} from '@nestjs/common';
import type { Request } from 'express';
import { Role } from '../generated/prisma/client.js';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { UsersService } from './users.service.js';

type AuthenticatedRequest = Request & {
  user: { sub: string; role: string };
};

@Controller('users')
export class UsersController {
  constructor(private readonly usersService: UsersService) {}

  // User directories contain private emails; only privileged roles can list them.
  @UseGuards(JwtAuthGuard)
  @Get()
  getUsers(@Req() request: AuthenticatedRequest) {
    const role = request.user.role;
    if (role !== Role.ADMIN && role !== Role.OWNER) {
      throw new ForbiddenException('Insufficient permissions');
    }

    return this.usersService.getUsers();
  }
}
