import { BadRequestException, Body, Controller, Get, Header, HttpCode, Param, ParseUUIDPipe, Patch, Post, Query, Req, UseGuards } from '@nestjs/common';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { CreateConversationDto } from './dto/create-conversation.dto.js';
import { SendMessageDto } from './dto/send-message.dto.js';
import { MessageHistoryDto } from './dto/message-history.dto.js';
import { ShareListingDto } from './dto/share-listing.dto.js';
import { MarkReadDto } from './dto/mark-read.dto.js';
import { RecipientSearchDto } from './dto/recipient-search.dto.js';
import { SetBlockDto, ChatReportDto } from './dto/chat-safety.dto.js';
import { ChatReportsQuery } from './dto/chat-reports-query.dto.js';
import { MessagingService } from './messaging.service.js';

type AuthenticatedRequest = Request & { user: { sub: string; role: string } };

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

  @Get('notifications')
  @Header('Cache-Control', 'private, no-store')
  notifications(@Req() req: AuthenticatedRequest) {
    return this.messaging.notifications(req.user.sub);
  }

  @Get('shareable-listings')
  @Header('Cache-Control', 'private, no-store')
  listings(@Query('q') q: string | undefined) {
    if (q !== undefined && (typeof q !== 'string' || q.length > 80)) throw new BadRequestException('Invalid search');
    return this.messaging.shareableListings(q ?? '');
  }

  @Get('reports')
  @Header('Cache-Control', 'private, no-store')
  reports(@Req() req: AuthenticatedRequest, @Query() query: ChatReportsQuery) { return this.messaging.reports(req.user.role, query); }

  @Patch('reports/:id/resolve')
  @Header('Cache-Control', 'private, no-store')
  resolve(@Req() req: AuthenticatedRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.messaging.resolveReport(req.user.sub, req.user.role, id);
  }

  @Get(':id/safety')
  @Header('Cache-Control', 'private, no-store')
  safety(@Req() req: AuthenticatedRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.messaging.safety(req.user.sub, id);
  }

  @Patch(':id/block')
  @Header('Cache-Control', 'private, no-store')
  block(@Req() req: AuthenticatedRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: SetBlockDto) {
    return this.messaging.setBlock(req.user.sub, id, body.blocked);
  }

  @Post(':id/report')
  @HttpCode(200)
  @Header('Cache-Control', 'private, no-store')
  report(@Req() req: AuthenticatedRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: ChatReportDto) {
    return this.messaging.report(req.user.sub, id, body.reason, body.detail);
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
