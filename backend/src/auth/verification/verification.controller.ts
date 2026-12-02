import {
  BadRequestException, ConflictException, Controller, Get, Header,
  HttpCode, HttpException, HttpStatus, Post, Body, Req, UseGuards,
  ServiceUnavailableException,
} from '@nestjs/common';
import type { Request } from 'express';
import { AllowUnverifiedEmail } from '../guards/jwt-auth/allow-unverified-email.decorator.js';
import { JwtAuthGuard } from '../guards/jwt-auth/jwt-auth.guard.js';
import { MailDeliveryError } from '../../mail/mail.service.js';
import { VerificationService } from './verification.service.js';
import { VerificationDeliveryService } from './verification-delivery.service.js';
import { ChangeUnverifiedEmailDto } from './change-email.dto.js';
import { VerifyEmailDto } from './verify-email.dto.js';
import { getOtpSecret } from './otp.utils.js';

type AuthenticatedRequest = Request & { user: { sub: string } };

@Controller('auth/verification')
@UseGuards(JwtAuthGuard)
export class VerificationController {
  constructor(
    private readonly verification: VerificationService,
    private readonly delivery: VerificationDeliveryService,
  ) {}

  @AllowUnverifiedEmail()
  @Get('status')
  @Header('Cache-Control', 'private, no-store')
  status(@Req() request: AuthenticatedRequest) {
    return this.verification.getEmailStatus(request.user.sub);
  }

  @AllowUnverifiedEmail()
  @Post('send')
  @HttpCode(200)
  @Header('Cache-Control', 'private, no-store')
  async send(@Req() request: AuthenticatedRequest) {
    this.requireOtpConfiguration();
    try {
      const result = await this.delivery.sendEmailChallenge(request.user.sub);
      if (result.status === 'rate_limited') {
        throw new HttpException({ code: 'VERIFICATION_RATE_LIMITED', message: 'Please wait before requesting another code' }, HttpStatus.TOO_MANY_REQUESTS);
      }
      if (result.status === 'unavailable') {
        throw new ConflictException({ code: 'VERIFICATION_UNAVAILABLE', message: 'Verification is unavailable for this account' });
      }
      return { verificationId: result.verificationId, expiresAt: result.expiresAt };
    } catch (error) {
      if (error instanceof MailDeliveryError) {
        throw new ServiceUnavailableException({ code: 'EMAIL_DELIVERY_UNAVAILABLE', message: 'Email delivery is temporarily unavailable' });
      }
      throw error;
    }
  }

  @AllowUnverifiedEmail()
  @Post('change-email')
  @HttpCode(200)
  @Header('Cache-Control', 'private, no-store')
  changeEmail(@Req() request: AuthenticatedRequest, @Body() body: ChangeUnverifiedEmailDto) {
    return this.verification.changeUnverifiedEmail(request.user.sub, body.email, body.password);
  }

  @AllowUnverifiedEmail()
  @Post('confirm')
  @HttpCode(200)
  @Header('Cache-Control', 'private, no-store')
  async confirm(@Req() request: AuthenticatedRequest, @Body() body: VerifyEmailDto) {
    this.requireOtpConfiguration();
    const result = await this.verification.verifyEmail(request.user.sub, body.verificationId, body.code);
    switch (result.status) {
      case 'verified': return { verified: true, message: 'Email verified. Please sign in again.' };
      case 'expired': throw new BadRequestException({ code: 'VERIFICATION_EXPIRED', message: 'Request a new verification code' });
      case 'locked': throw new HttpException({ code: 'VERIFICATION_LOCKED', message: 'Request a new verification code' }, HttpStatus.TOO_MANY_REQUESTS);
      case 'unavailable': throw new ConflictException({ code: 'VERIFICATION_UNAVAILABLE', message: 'Verification is unavailable for this account' });
      default: throw new BadRequestException({ code: 'VERIFICATION_INVALID', message: 'Invalid verification code' });
    }
  }

  private requireOtpConfiguration() {
    try { getOtpSecret(); }
    catch {
      throw new ServiceUnavailableException({ code: 'VERIFICATION_NOT_CONFIGURED', message: 'Verification is temporarily unavailable' });
    }
  }
}
