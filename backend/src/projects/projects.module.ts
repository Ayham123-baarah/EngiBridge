import { Module } from '@nestjs/common';
import { PrismaModule } from '../prisma/prisma.module.js';
import { AuthModule } from '../auth/auth.module.js';
import { ProjectsController } from './projects.controller.js';
import { ProjectModerationController } from './project-moderation.controller.js';
import { ProjectModerationService } from './project-moderation.service.js';
import { ProjectsService } from './projects.service.js';

@Module({
  imports: [PrismaModule, AuthModule],
  controllers: [ProjectsController, ProjectModerationController],
  providers: [ProjectsService, ProjectModerationService],
})
export class ProjectsModule {}
