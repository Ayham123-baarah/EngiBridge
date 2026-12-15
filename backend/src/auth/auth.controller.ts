
import {
  Body,
  Patch,
  Controller,
  Get,
  Header,
  Query,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import type { Request } from 'express';

import { AuthService } from './auth.service.js';
import { AuthEntryRateLimit } from './auth-entry-rate-limit.js';
import { RegisterDto } from './dto/register.dto.js';
import { LoginDto } from './dto/login.dto.js';
import { SellerContactDto } from './dto/seller-contact.dto.js';
import { UpdateProfileDto } from './dto/update-profile.dto.js';
import { ChangePasswordDto } from './dto/change-password.dto.js';
import { AllowUnverifiedEmail } from './guards/jwt-auth/allow-unverified-email.decorator.js';
import { JwtAuthGuard } from './guards/jwt-auth/jwt-auth.guard.js';

type AuthenticatedRequest = Request & {
  user: {
    sub: string;
    role: string;
  };
};

@Controller('auth')
export class AuthController {
  constructor(private readonly authService: AuthService, private readonly entryLimit: AuthEntryRateLimit) {}

  @Post('register')
  @Header('Cache-Control', 'private, no-store')
  register(@Req() req: Request, @Body() data: RegisterDto) {
    this.entryLimit.check(req.ip ?? req.socket.remoteAddress ?? 'unknown', 'register');
    return this.authService.register(data);
  }

  @Post('login')
  @Header('Cache-Control', 'private, no-store')
  login(@Req() req: Request, @Body() data: LoginDto) {
    this.entryLimit.check(req.ip ?? req.socket.remoteAddress ?? 'unknown', 'login');
    return this.authService.login(data);
  }

  @Get('username-available')
  @Header('Cache-Control', 'private, no-store')
  usernameAvailable(@Req() req: Request, @Query('username') username: string) {
    this.entryLimit.check(req.ip ?? req.socket.remoteAddress ?? 'unknown', 'username');
    return this.authService.usernameAvailable(username);
  }

  @UseGuards(JwtAuthGuard)
  @AllowUnverifiedEmail()
  @Get('me')
  getProfile(@Req() request: AuthenticatedRequest) {
    return this.authService.getProfile(request.user.sub);
  }

  @UseGuards(JwtAuthGuard)
  @Patch('me')
  updateProfile(
    @Req() request: AuthenticatedRequest,
    @Body() body: UpdateProfileDto,
  ) {
    return this.authService.updateProfile(request.user.sub, body);
  }
  @UseGuards(JwtAuthGuard)
  @Get('me/contact')
  @Header('Cache-Control', 'private, no-store')
  getContact(@Req() request: AuthenticatedRequest) {
    return this.authService.getContact(request.user.sub);
  }

  @UseGuards(JwtAuthGuard)
  @Patch('me/contact')
  @Header('Cache-Control', 'private, no-store')
  updateContact(@Req() request: AuthenticatedRequest, @Body() body: SellerContactDto) {
    return this.authService.updateContact(request.user.sub, body);
  }

  @UseGuards(JwtAuthGuard)
  @AllowUnverifiedEmail()
  @Post('logout')
  logout(@Req() request: AuthenticatedRequest) {
    return this.authService.logout(request.user.sub);
  }

  @UseGuards(JwtAuthGuard)
  @Patch('password')
  changePassword(
    @Req() request: AuthenticatedRequest,
    @Body() body: ChangePasswordDto,
  ) {
    return this.authService.changePassword(request.user.sub, body);
  }
}
