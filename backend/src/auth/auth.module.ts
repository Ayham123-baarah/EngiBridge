import 'dotenv/config';
import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { AuthController } from './auth.controller.js';
import { AuthService } from './auth.service.js';
import { ProfileIdentityController } from './profile-identity.controller.js';
import { ProfileIdentityService } from './profile-identity.service.js';
import { PrismaModule } from '../prisma/prisma.module.js';
import { JwtAuthGuard } from './guards/jwt-auth/jwt-auth.guard.js';
import { MailModule } from '../mail/mail.module.js';
import { VerificationService } from './verification/verification.service.js';
import { VerificationDeliveryService } from './verification/verification-delivery.service.js';
import { VerificationController } from './verification/verification.controller.js';
import { getJwtSecret } from './jwt-secret.js';

@Module({
  imports: [
    PrismaModule,
    MailModule,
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
  controllers: [AuthController, ProfileIdentityController, VerificationController],
  providers: [AuthService, JwtAuthGuard, ProfileIdentityService, VerificationService, VerificationDeliveryService],
  exports: [JwtModule, JwtAuthGuard],
})
export class AuthModule {}
