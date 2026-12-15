import { Module } from '@nestjs/common';
import { PrismaModule } from '../prisma/prisma.module.js';
import { AuthModule } from '../auth/auth.module.js';
import { MarketplaceController } from './marketplace.controller.js';
import { MarketplaceService } from './marketplace.service.js';

import { FavoritesController } from './favorites.controller.js';
import { FavoritesService } from './favorites.service.js';

import { MarketplaceOrdersController } from './marketplace-orders.controller.js';
import { MarketplaceOrdersService } from './marketplace-orders.service.js';

@Module({
  imports: [PrismaModule, AuthModule],
  providers: [MarketplaceService, FavoritesService, MarketplaceOrdersService],
  controllers: [MarketplaceController, FavoritesController, MarketplaceOrdersController],
})
export class MarketplaceModule {}
