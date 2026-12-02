import { Body, Controller, Get, Header, HttpCode, Param, ParseUUIDPipe, Post, Req, UseGuards } from '@nestjs/common';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { CreateConversationDto } from './dto/create-conversation.dto.js';
import { MessagingService } from './messaging.service.js';

type AuthenticatedRequest = Request & { user: { sub: string } };

@Controller('messaging/conversations')
@UseGuards(JwtAuthGuard)
export class MessagingController {
  constructor(private readonly messaging: MessagingService) {}

  @Post()
  @HttpCode(200)
  @Header('Cache-Control', 'private, no-store')
  open(@Req() request: AuthenticatedRequest, @Body() body: CreateConversationDto) {
    return this.messaging.openConversation(request.user.sub, body.recipientId);
  }

  @Get(':id')
  @Header('Cache-Control', 'private, no-store')
  get(@Req() request: AuthenticatedRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.messaging.getConversation(request.user.sub, id);
  }
}
