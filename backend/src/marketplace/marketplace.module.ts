import { Module } from '@nestjs/common';
import { PrismaModule } from '../prisma/prisma.module.js';
import { AuthModule } from '../auth/auth.module.js';
import { MarketplaceController } from './marketplace.controller.js';
import { MarketplaceService } from './marketplace.service.js';

import { FavoritesController } from './favorites.controller.js';
import { FavoritesService } from './favorites.service.js';

@Module({
  imports: [PrismaModule, AuthModule],
  providers: [MarketplaceService, FavoritesService],
  controllers: [MarketplaceController, FavoritesController],
})
export class MarketplaceModule {}
