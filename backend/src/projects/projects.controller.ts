import {
  Body, Controller, Delete, Get, Header, Param, ParseUUIDPipe, Patch, Post, Put, Query, Req, UseGuards,
} from '@nestjs/common';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { CreateProjectDto, EditProjectDto, ProjectListQuery, ProjectRevisionDto, SaveProjectDto, LikeProjectDto, ProjectLikesQuery, ProjectCommentDto, ProjectCommentQuery, InviteProjectMemberDto, RespondProjectInvitationDto } from './dto/project.dto.js';
import { CommunityReportDto } from '../community/community.dto.js';
import { ProjectsService } from './projects.service.js';

type AuthRequest = Request & { user: { sub: string; role: string } };

@Controller('projects')
export class ProjectsController {
  constructor(private readonly projects: ProjectsService) {}

  @Get('categories')
  async categories() { return { items: await this.projects.categories() }; }

  @Get('approved')
  @Header('Cache-Control', 'no-store')
  approved(@Query() query: ProjectListQuery) { return this.projects.approved(query); }

  @Get('by-owner/:ownerId')
  @Header('Cache-Control', 'no-store')
  byOwner(@Param('ownerId', ParseUUIDPipe) ownerId: string, @Query() query: ProjectListQuery) {
    return this.projects.approved(query, undefined, ownerId);
  }

  @Get('mine')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  mine(@Req() req: AuthRequest, @Query() query: ProjectListQuery) {
    return this.projects.mine(req.user.sub, query);
  }

  @Get('mine/:id')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  mineDetail(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.projects.mineDetail(id, req.user.sub);
  }

  @Get('saved')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  saved(@Req() req: AuthRequest, @Query() query: ProjectListQuery) {
    return this.projects.approved(query, req.user.sub);
  }

  @Get('saved/ids')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  savedIds(@Req() req: AuthRequest) {
    return this.projects.savedIds(req.user.sub);
  }

  @Put(':id/save')
  @UseGuards(JwtAuthGuard)
  save(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: SaveProjectDto) {
    return this.projects.setSaved(id, req.user.sub, body.saved);
  }

  @Get(':id/like')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  likeState(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.projects.likeState(id, req.user.sub);
  }

  @Put(':id/like')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  like(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: LikeProjectDto) {
    return this.projects.setLiked(id, req.user.sub, body.liked);
  }

  @Get(':id/likes')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  likes(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Query() query: ProjectLikesQuery) {
    return this.projects.likes(id, req.user.sub, query.page);
  }

  @Get(':id/comments')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  comments(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Query() query: ProjectCommentQuery) {
    return this.projects.comments(id, req.user.sub, query);
  }

  @Post(':id/comments')
  @UseGuards(JwtAuthGuard)
  comment(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: ProjectCommentDto) {
    return this.projects.comment(id, req.user.sub, body);
  }

  @Put(':id/comments/:commentId/like')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  likeComment(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string,
    @Param('commentId', ParseUUIDPipe) commentId: string, @Body() body: LikeProjectDto) {
    return this.projects.setCommentLiked(id, commentId, req.user.sub, body.liked);
  }

  @Delete(':id/comments/:commentId')
  @UseGuards(JwtAuthGuard)
  deleteComment(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string,
    @Param('commentId', ParseUUIDPipe) commentId: string) {
    return this.projects.deleteComment(id, commentId, req.user.sub);
  }

  @Post(':id/report')
  @UseGuards(JwtAuthGuard)
  report(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: CommunityReportDto) {
    return this.projects.report(id, req.user.sub, body);
  }

  @Post(':id/comments/:commentId/report')
  @UseGuards(JwtAuthGuard)
  reportComment(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string,
    @Param('commentId', ParseUUIDPipe) commentId: string, @Body() body: CommunityReportDto) {
    return this.projects.report(id, req.user.sub, body, commentId);
  }

  @Get('invitations')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  invitations(@Req() req: AuthRequest) { return this.projects.invitations(req.user.sub); }

  @Patch('invitations/:memberId/respond')
  @UseGuards(JwtAuthGuard)
  respond(@Req() req: AuthRequest, @Param('memberId', ParseUUIDPipe) memberId: string,
    @Body() body: RespondProjectInvitationDto) {
    return this.projects.respond(memberId, req.user.sub, body.accept);
  }

  @Patch('invitations/:memberId/leave')
  @UseGuards(JwtAuthGuard)
  leave(@Req() req: AuthRequest, @Param('memberId', ParseUUIDPipe) memberId: string) {
    return this.projects.leave(memberId, req.user.sub);
  }

  @Get(':id/team')
  @UseGuards(JwtAuthGuard)
  @Header('Cache-Control', 'private, no-store')
  team(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string) {
    return this.projects.team(id, req.user.sub);
  }

  @Post(':id/team')
  @UseGuards(JwtAuthGuard)
  invite(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: InviteProjectMemberDto) {
    return this.projects.invite(id, req.user.sub, body.email);
  }

  @Post(':id/team/users/:userId')
  @UseGuards(JwtAuthGuard)
  inviteUser(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string,
    @Param('userId', ParseUUIDPipe) userId: string) {
    return this.projects.inviteUser(id, req.user.sub, userId);
  }

  @Patch(':id/team/:memberId/cancel')
  @UseGuards(JwtAuthGuard)
  cancel(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string,
    @Param('memberId', ParseUUIDPipe) memberId: string) {
    return this.projects.cancelInvite(id, memberId, req.user.sub);
  }

  @Patch(':id/team/:memberId/remove')
  @UseGuards(JwtAuthGuard)
  removeMember(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string,
    @Param('memberId', ParseUUIDPipe) memberId: string) {
    return this.projects.removeMember(id, memberId, req.user.sub);
  }

  @Get(':id')
  @Header('Cache-Control', 'no-store')
  detail(@Param('id', ParseUUIDPipe) id: string) { return this.projects.detail(id); }

  @Post()
  @UseGuards(JwtAuthGuard)
  create(@Req() req: AuthRequest, @Body() body: CreateProjectDto) {
    return this.projects.create(req.user.sub, body);
  }

  @Patch(':id')
  @UseGuards(JwtAuthGuard)
  edit(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: EditProjectDto) {
    return this.projects.edit(id, req.user.sub, body);
  }

  @Patch(':id/submit')
  @UseGuards(JwtAuthGuard)
  submit(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: ProjectRevisionDto) {
    return this.projects.submit(id, req.user.sub, body.revision);
  }

  @Patch(':id/archive')
  @UseGuards(JwtAuthGuard)
  archive(@Req() req: AuthRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: ProjectRevisionDto) {
    return this.projects.archive(id, req.user.sub, body.revision);
  }
}
