import { Body, Controller, Delete, Get, Header, Param, ParseUUIDPipe, Patch, Post, Put, Query, Req, UseGuards } from '@nestjs/common';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { CommunityAnswerDto, CommunityFollowDto, CommunityCommentDto, CommunityFeedQuery, CommunityPageQuery, CommunityPostDto, CommunityReactionDto } from './community.dto.js';
import { CommunityService } from './community.service.js';

type Actor = Request & { user: { sub: string; role: string } };
@Controller('community')
@UseGuards(JwtAuthGuard)
export class CommunityController {
  constructor(private readonly service: CommunityService) {}
  @Get('posts') @Header('Cache-Control', 'private, no-store')
  feed(@Req() req: Actor, @Query() query: CommunityFeedQuery) { return this.service.feed(req.user.sub, query); }
  @Post('posts')
  create(@Req() req: Actor, @Body() body: CommunityPostDto) { return this.service.create(req.user.sub, body); }
  @Patch('posts/:id')
  edit(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Body() body: CommunityPostDto) { return this.service.edit(req.user.sub, id, body); }
  @Delete('posts/:id')
  remove(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string) { return this.service.remove(req.user.sub, id); }
  @Put('posts/:id/reaction')
  react(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Body() body: CommunityReactionDto) { return this.service.react(req.user.sub, id, body); }
  @Get('posts/:id/comments') @Header('Cache-Control', 'private, no-store')
  comments(@Param('id', ParseUUIDPipe) id: string, @Query() query: CommunityPageQuery) { return this.service.comments(id, query.page); }
  @Post('posts/:id/comments')
  comment(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Body() body: CommunityCommentDto) { return this.service.comment(req.user.sub, id, body); }
  @Delete('comments/:id')
  deleteComment(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string) { return this.service.deleteComment(req.user.sub, id); }

  @Get('discover') @Header('Cache-Control', 'private, no-store')
  discover(@Req() req: Actor) { return this.service.discover(req.user.sub); }
  @Put('members/:id/follow')
  follow(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Body() body: CommunityFollowDto) { return this.service.follow(req.user.sub, id, body); }
  @Put('posts/:id/answer')
  answer(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Body() body: CommunityAnswerDto) { return this.service.answer(req.user.sub, id, body); }
}
