
import { NestFactory } from '@nestjs/core';
import { ValidationPipe } from '@nestjs/common';
import type { Server } from 'node:http';
import { MessagingRealtimeService } from './messaging/messaging-realtime.service.js';
import { AppModule } from './app.module.js';

async function bootstrap() {
  const app = await NestFactory.create(AppModule);

  // Flutter web uses a different localhost port from the API during development.
  // Production origins must be explicitly configured; never allow arbitrary sites.
  const configuredOrigins = (process.env.CORS_ORIGINS ?? '')
    .split(',')
    .map((origin) => origin.trim())
    .filter(Boolean);
  const allowOrigin = (origin: string | undefined) =>
    !origin || configuredOrigins.includes(origin) ||
    (process.env.NODE_ENV !== 'production' &&
      /^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin));
  app.enableCors({ origin: (origin: string | undefined, callback: (error: Error | null, allow?: boolean) => void) =>
    callback(null, allowOrigin(origin)) });
  app.get(MessagingRealtimeService).attach(app.getHttpServer() as Server, allowOrigin);

  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
    }),
  );

  await app.listen(process.env.PORT ?? 3000);
}

void bootstrap();
