import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module.js';
import { PrismaModule } from '../prisma/prisma.module.js';
import { CatalogController } from './catalog.controller.js';
import { CatalogMediaController } from './catalog-media.controller.js';
import { CatalogService } from './catalog.service.js';

@Module({
  imports: [PrismaModule, AuthModule],
  controllers: [CatalogController, CatalogMediaController],
  providers: [CatalogService],
})
export class CatalogModule {}
