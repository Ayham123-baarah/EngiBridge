import { Body, Controller, Header, HttpCode, Param, ParseUUIDPipe, Post, Req, UseGuards } from '@nestjs/common';
import type { Request } from 'express';
import { JwtAuthGuard } from '../guards/jwt-auth/jwt-auth.guard.js';
import { DeleteAccountDto } from './account-deletion.dto.js';
import { AccountDeletionService } from './account-deletion.service.js';

type AuthenticatedRequest = Request & { user: { sub: string; role: string } };

@Controller()
@UseGuards(JwtAuthGuard)
export class AccountDeletionController {
  constructor(private readonly deletion: AccountDeletionService) {}

  @Post('auth/account/delete')
  @HttpCode(200)
  @Header('Cache-Control', 'private, no-store')
  deleteSelf(@Req() req: AuthenticatedRequest, @Body() body: DeleteAccountDto) {
    return this.deletion.remove(req.user.sub, req.user.sub, body.currentPassword, false);
  }

  @Post('users/:id/delete')
  @HttpCode(200)
  @Header('Cache-Control', 'private, no-store')
  deleteUser(@Req() req: AuthenticatedRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: DeleteAccountDto) {
    return this.deletion.remove(req.user.sub, id, body.currentPassword, true);
  }
}
