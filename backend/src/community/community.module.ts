import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module.js';
import { PrismaModule } from '../prisma/prisma.module.js';
import { CommunityController } from './community.controller.js';
import { CommunityService } from './community.service.js';
import { PlatformActivityController } from './platform-activity.controller.js';
import { PlatformActivityService } from './platform-activity.service.js';
@Module({ imports: [AuthModule, PrismaModule], controllers: [CommunityController, PlatformActivityController], providers: [CommunityService, PlatformActivityService] })
export class CommunityModule {}
