import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module.js';
import { PrismaModule } from '../prisma/prisma.module.js';
import { MessagingController } from './messaging.controller.js';
import { MessagingRealtimeService } from './messaging-realtime.service.js';
import { MessagingService } from './messaging.service.js';

@Module({
  imports: [AuthModule, PrismaModule],
  controllers: [MessagingController],
  providers: [MessagingService, MessagingRealtimeService],
  exports: [MessagingRealtimeService],
})
export class MessagingModule {}
