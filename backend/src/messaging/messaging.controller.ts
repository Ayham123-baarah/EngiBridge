import { Body, Controller, Get, Header, HttpCode, Param, ParseUUIDPipe, Post, Query, Req, UseGuards } from '@nestjs/common';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { CreateConversationDto } from './dto/create-conversation.dto.js';
import { SendMessageDto } from './dto/send-message.dto.js';
import { MessageHistoryDto } from './dto/message-history.dto.js';
import { ShareListingDto } from './dto/share-listing.dto.js';
import { MarkReadDto } from './dto/mark-read.dto.js';
import { RecipientSearchDto } from './dto/recipient-search.dto.js';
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

  @Get()
  @Header('Cache-Control', 'private, no-store')
  inbox(@Req() request: AuthenticatedRequest, @Query() query: MessageHistoryDto) {
    return this.messaging.getInbox(request.user.sub, query.limit, query.before);
  }

  @Get('unread-count')
  @Header('Cache-Control', 'private, no-store')
  unread(@Req() request: AuthenticatedRequest) {
    return this.messaging.getUnreadCount(request.user.sub);
  }

  @Get('recipients')
  @Header('Cache-Control', 'private, no-store')
  recipients(@Req() request: AuthenticatedRequest, @Query() query: RecipientSearchDto) {
    return this.messaging.searchRecipients(request.user.sub, query.q);
  }

  @Get(':id')
  @Header('Cache-Control', 'private, no-store')
  get(@Req() request: AuthenticatedRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.messaging.getConversation(request.user.sub, id);
  }

  @Post(':id/messages')
  @HttpCode(200)
  @Header('Cache-Control', 'private, no-store')
  send(@Req() request: AuthenticatedRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: SendMessageDto) {
    return this.messaging.sendText(request.user.sub, id, body.clientMessageId, body.body);
  }

  @Post(':id/share-listing')
  @HttpCode(200)
  @Header('Cache-Control', 'private, no-store')
  share(@Req() request: AuthenticatedRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: ShareListingDto) {
    return this.messaging.shareListing(request.user.sub, id, body.clientMessageId, body.listingId, body.body);
  }

  @Get(':id/messages')
  @Header('Cache-Control', 'private, no-store')
  history(@Req() request: AuthenticatedRequest, @Param('id', ParseUUIDPipe) id: string, @Query() query: MessageHistoryDto) {
    return this.messaging.getMessages(request.user.sub, id, query.limit, query.before);
  }

  @Post(':id/read')
  @HttpCode(200)
  @Header('Cache-Control', 'private, no-store')
  read(@Req() request: AuthenticatedRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: MarkReadDto) {
    return this.messaging.markRead(request.user.sub, id, body.messageIds);
  }
}
