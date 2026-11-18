import 'dotenv/config';
import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { AuthController } from './auth.controller.js';
import { AuthService } from './auth.service.js';
import { PrismaModule } from '../prisma/prisma.module.js';
import { JwtAuthGuard } from './guards/jwt-auth/jwt-auth.guard.js';
import { getJwtSecret } from './jwt-secret.js';

@Module({
  imports: [
    PrismaModule,
    JwtModule.register({
      secret: getJwtSecret(process.env.JWT_SECRET),
      signOptions: {
        expiresIn: '1h',
        algorithm: 'HS256',
      },
      verifyOptions: {
        algorithms: ['HS256'],
      },
    }),
  ],
  controllers: [AuthController],
  providers: [AuthService, JwtAuthGuard],
  exports: [JwtModule, JwtAuthGuard],
})
export class AuthModule {}
