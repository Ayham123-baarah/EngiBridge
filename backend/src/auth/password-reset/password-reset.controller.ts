import { BadRequestException, Body, Controller, Header, HttpCode, Post, Req, ServiceUnavailableException } from '@nestjs/common';
import type { Request } from 'express';
import { MailDeliveryError } from '../../mail/mail.service.js';
import { getOtpSecret } from '../verification/otp.utils.js';
import { CompletePasswordResetDto, RequestPasswordResetDto } from './password-reset.dto.js';
import { PasswordResetRateLimit } from './password-reset-rate-limit.js';
import { PasswordResetService } from './password-reset.service.js';

@Controller('auth/password-reset')
export class PasswordResetController {
  constructor(private readonly reset: PasswordResetService, private readonly limit: PasswordResetRateLimit) {}

  @Post('request')
  @HttpCode(200)
  @Header('Cache-Control', 'private, no-store')
  async request(@Req() req: Request, @Body() body: RequestPasswordResetDto) {
    this.limit.check(req.ip ?? req.socket.remoteAddress ?? 'unknown', 'request');
    this.requireOtp();
    try {
      return await this.reset.request(body.email);
    } catch (error) {
      if (error instanceof MailDeliveryError) throw new ServiceUnavailableException('Password recovery is temporarily unavailable');
      throw error;
    }
  }

  @Post('complete')
  @HttpCode(200)
  @Header('Cache-Control', 'private, no-store')
  async complete(@Req() req: Request, @Body() body: CompletePasswordResetDto) {
    this.limit.check(req.ip ?? req.socket.remoteAddress ?? 'unknown', 'complete');
    this.requireOtp();
    if (!await this.reset.complete(body.verificationId, body.code, body.newPassword)) {
      throw new BadRequestException({ code: 'RESET_INVALID', message: 'Invalid or expired reset code. Request a new code if necessary' });
    }
    return { reset: true, message: 'Password changed. Please sign in again.' };
  }

  private requireOtp() {
    try { getOtpSecret(); }
    catch { throw new ServiceUnavailableException('Password recovery is temporarily unavailable'); }
  }
}
