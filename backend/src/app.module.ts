
import { Module } from '@nestjs/common';
import { AdminModule } from './admin/admin.module.js';
import { AiModule } from './ai/ai.module.js';
import { AppController } from './app.controller.js';
import { AppService } from './app.service.js';
import { UsersModule } from './users/users.module.js';
import { PrismaModule } from './prisma/prisma.module.js';
import { AuthModule } from './auth/auth.module.js';
import { CatalogModule } from './catalog/catalog.module.js';
import { MarketplaceModule } from './marketplace/marketplace.module.js';
import { MessagingModule } from './messaging/messaging.module.js';
import { ProjectsModule } from './projects/projects.module.js';

import { CommunityModule } from './community/community.module.js';

@Module({
  imports: [UsersModule, PrismaModule, AuthModule, CatalogModule, MarketplaceModule, AdminModule, MessagingModule, ProjectsModule, CommunityModule, AiModule],
  controllers: [AppController],
  providers: [AppService],
})
export class AppModule {}
