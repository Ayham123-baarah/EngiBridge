import {
  Body,
  Controller,
  Header,
  HttpCode,
  Inject,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import type { Request } from 'express';
import { JwtAuthGuard } from '../auth/guards/jwt-auth/jwt-auth.guard.js';
import { parsePlannerRequest } from './dto/planner-request.dto.js';
import { PlannerService } from './planner.service.js';

@Controller('ai')
@UseGuards(JwtAuthGuard)
export class PlannerController {
  constructor(
    @Inject(PlannerService) private readonly planner: PlannerService,
  ) {}

  @Post('planner')
  @HttpCode(200)
  @Header('Cache-Control', 'private, no-store')
  plan(@Req() req: Request & { user: { sub: string } }, @Body() body: unknown) {
    return this.planner.plan(req.user.sub, parsePlannerRequest(body));
  }

  @Post('planner/estimate')
  @HttpCode(200)
  @Header('Cache-Control', 'private, no-store')
  reprice(@Body() body: unknown) {
    return this.planner.reprice(body);
  }
}
