import { Body, UploadedFiles, UseInterceptors, Controller, Delete, Get, Header, Param, ParseUUIDPipe, Patch, Post, Put, Query, Req, UseGuards } from '@nestjs/common';
import { FilesInterceptor } from '@nestjs/platform-express';
import { COMMUNITY_FILE_LIMIT, COMMUNITY_FILE_COUNT, type CommunityUpload } from './community-media.js';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { ContentReportsQuery, CommunityActivityReadDto, CommunityReportDto, CommunityResolveDto, RestoreReportedListingDto, CommunityReferenceQuery, CommunityAnswerDto, CommunityFollowDto, CommunityCommentDto, CommunityFeedQuery, CommunityPageQuery, CommunityPostDto, CommunityReactionDto } from './community.dto.js';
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
  @Get('posts/:id/likes') @Header('Cache-Control', 'private, no-store')
  likes(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Query() query: CommunityPageQuery) { return this.service.likes(req.user.sub, id, query.page); }
  @Get('posts/:id/comments') @Header('Cache-Control', 'private, no-store')
  comments(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Query() query: CommunityPageQuery) { return this.service.comments(req.user.sub,id, query.page); }
  @Post('posts/:id/comments')
  comment(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Body() body: CommunityCommentDto) { return this.service.comment(req.user.sub, id, body); }
  @Put('comments/:id/like')
  likeComment(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Body() body: CommunityFollowDto) { return this.service.likeComment(req.user.sub,id,body.active); }
  @Delete('comments/:id')
  deleteComment(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string) { return this.service.deleteComment(req.user.sub, id); }

  @Get('discover') @Header('Cache-Control', 'private, no-store')
  discover(@Req() req: Actor) { return this.service.discover(req.user.sub); }
  @Put('members/:id/follow')
  follow(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Body() body: CommunityFollowDto) { return this.service.follow(req.user.sub, id, body); }
  @Put('posts/:id/answer')
  answer(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Body() body: CommunityAnswerDto) { return this.service.answer(req.user.sub, id, body); }

  @Post('posts/media')
  @UseInterceptors(FilesInterceptor('files', COMMUNITY_FILE_COUNT, { limits: { files: COMMUNITY_FILE_COUNT, fileSize: COMMUNITY_FILE_LIMIT, fields:4, fieldSize:20000, parts:9 } }))
  createMedia(@Req() req: Actor, @Body() body: CommunityPostDto, @UploadedFiles() files: CommunityUpload[]) {
    return this.service.create(req.user.sub, body, files ?? []);
  }
  @Get('references') @Header('Cache-Control', 'private, no-store')
  references(@Query() query: CommunityReferenceQuery) { return this.service.searchReferences(query.kind, query.q); }
  @Get('posts/:id/attachments/:itemId') @Header('Cache-Control', 'private, no-store')
  attachment(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Param('itemId', ParseUUIDPipe) itemId: string) { return this.service.attachment(req.user.sub,id,itemId); }
  @Delete('posts/:id/attachments/:itemId')
  removeAttachment(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Param('itemId', ParseUUIDPipe) itemId: string) { return this.service.removeAttachment(req.user.sub,id,itemId); }

  @Post('posts/:id/repost')
  repost(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string) { return this.service.repost(req.user.sub,id); }
  @Get('members/:id/social') @Header('Cache-Control','private, no-store')
  social(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string) { return this.service.social(req.user.sub,id); }
  @Get('members/:id/followers') @Header('Cache-Control','private, no-store')
  followers(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Query() query: CommunityPageQuery) { return this.service.connections(req.user.sub,id,'followers',query.page); }
  @Get('members/:id/following') @Header('Cache-Control','private, no-store')
  following(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Query() query: CommunityPageQuery) { return this.service.connections(req.user.sub,id,'following',query.page); }

  @Put('members/:id/block')
  block(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Body() body: CommunityFollowDto) { return this.service.block(req.user.sub,id,body.active); }
  @Get('blocked') @Header('Cache-Control','private, no-store')
  blocked(@Req() req: Actor, @Query() query: CommunityPageQuery) { return this.service.blocked(req.user.sub,query.page); }
  @Post('posts/:id/report')
  reportPost(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Body() body: CommunityReportDto) { return this.service.report(req.user.sub,'POST',id,body); }
  @Post('comments/:id/report')
  reportComment(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Body() body: CommunityReportDto) { return this.service.report(req.user.sub,'COMMENT',id,body); }
  @Post('listings/:id/report')
  reportListing(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Body() body: CommunityReportDto) { return this.service.report(req.user.sub,'LISTING',id,body); }
  @Get('reports') @Header('Cache-Control','private, no-store')
  reports(@Req() req: Actor, @Query() query: ContentReportsQuery) { return this.service.reports(req.user.role,query); }
  @Patch('reports/:id')
  resolve(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Body() body: CommunityResolveDto) { return this.service.resolve(req.user.sub,req.user.role,id,body); }

  @Patch('reports/:id/restore-listing')
  restoreListing(@Req() req: Actor, @Param('id', ParseUUIDPipe) id: string, @Body() body: RestoreReportedListingDto) {
    return this.service.restoreReportedListing(req.user.sub,req.user.role,id,body);
  }

  @Get('activity') @Header('Cache-Control','private, no-store')
  activity(@Req() req: Actor) { return this.service.activity(req.user.sub); }
  @Put('activity/read')
  markActivityRead(@Req() req: Actor, @Body() body: CommunityActivityReadDto) { return this.service.markActivityRead(req.user.sub,body.through); }
}
