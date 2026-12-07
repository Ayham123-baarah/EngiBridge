import { Module } from '@nestjs/common';
import { PrismaModule } from '../prisma/prisma.module.js';
import { AuthModule } from '../auth/auth.module.js';
import { ProjectsController } from './projects.controller.js';
import { ProjectModerationController } from './project-moderation.controller.js';
import { ProjectModerationService } from './project-moderation.service.js';
import { ProjectComponentsController } from './project-components.controller.js';
import { ProjectComponentsService } from './project-components.service.js';
import { ProjectImagesController } from './project-images.controller.js';
import { ProjectImagesService } from './project-images.service.js';
import { ProjectResourcesController } from './project-resources.controller.js';
import { ProjectResourcesService } from './project-resources.service.js';
import { ProjectsService } from './projects.service.js';

@Module({
  imports: [PrismaModule, AuthModule],
  controllers: [ProjectsController, ProjectModerationController, ProjectComponentsController, ProjectImagesController, ProjectResourcesController],
  providers: [ProjectsService, ProjectModerationService, ProjectComponentsService, ProjectImagesService, ProjectResourcesService],
})
export class ProjectsModule {}
