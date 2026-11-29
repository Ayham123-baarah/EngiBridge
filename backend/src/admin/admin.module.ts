import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module.js';
import { PrismaModule } from '../prisma/prisma.module.js';
import { AdminController } from './admin.controller.js';
@Module({ imports: [AuthModule, PrismaModule], controllers: [AdminController] })
export class AdminModule {}
