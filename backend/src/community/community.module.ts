import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module.js';
import { PrismaModule } from '../prisma/prisma.module.js';
import { CommunityController } from './community.controller.js';
import { CommunityService } from './community.service.js';
@Module({ imports: [AuthModule, PrismaModule], controllers: [CommunityController], providers: [CommunityService] })
export class CommunityModule {}
