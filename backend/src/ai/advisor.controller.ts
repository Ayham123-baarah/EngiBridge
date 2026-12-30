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
import { AdvisorService } from './advisor.service.js';
import { parseAdvisorRequest } from './dto/advisor-request.dto.js';

@Controller('ai')
@UseGuards(JwtAuthGuard)
export class AdvisorController {
  constructor(
    @Inject(AdvisorService) private readonly advisor: AdvisorService,
  ) {}

  @Post('advisor')
  @HttpCode(200)
  @Header('Cache-Control', 'private, no-store')
  advise(
    @Req() req: Request & { user: { sub: string } },
    @Body() body: unknown,
  ) {
    return this.advisor.advise(req.user.sub, parseAdvisorRequest(body));
  }
}
