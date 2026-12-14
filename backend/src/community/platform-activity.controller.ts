import { Body, Controller, Get, Header, Put, Req, UseGuards } from '@nestjs/common';
import { IsISO8601, IsString, MaxLength, MinLength } from 'class-validator';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { CommunityActivityReadDto } from './community.dto.js';
import { PlatformActivityService } from './platform-activity.service.js';

type Actor = Request & {user:{sub:string}};
class ActivityReadDto {
  @IsString() @MinLength(1) @MaxLength(180) eventKey!: string;
  @IsISO8601() createdAt!: string;
}
@Controller('notifications')
@UseGuards(JwtAuthGuard)
export class PlatformActivityController {
  constructor(private readonly service: PlatformActivityService) {}
  @Get('activity') @Header('Cache-Control','private, no-store')
  activity(@Req() req: Actor) { return this.service.activity(req.user.sub); }
  @Put('activity/read') @Header('Cache-Control','private, no-store')
  read(@Req() req: Actor,@Body() body:ActivityReadDto) { return this.service.read(req.user.sub,body.eventKey,body.createdAt); }
  @Put('activity/read-all') @Header('Cache-Control','private, no-store')
  readAll(@Req() req: Actor,@Body() body:CommunityActivityReadDto) { return this.service.readAll(req.user.sub,body.through); }
}
