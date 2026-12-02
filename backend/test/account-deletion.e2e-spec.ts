import { randomUUID } from 'node:crypto';
import { access, mkdir, mkdtemp, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { INestApplication, ValidationPipe } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import request from 'supertest';
import type { App } from 'supertest/types.js';
import { AppModule } from '../src/app.module.js';
import { PrismaService } from '../src/prisma/prisma.service.js';

describe('Account deletion (disposable PostgreSQL)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let media: string;
  const previousMedia = process.env.LISTING_MEDIA_DIR;
  const users: string[] = [];
  const components: string[] = [];
  const password = 'DeletionTest123';
  beforeAll(async () => {
    media = await mkdtemp(join(tmpdir(), 'engibridge-deletion-'));
    process.env.LISTING_MEDIA_DIR = media;
    const fixture = await Test.createTestingModule({ imports: [AppModule] }).compile();
    app = fixture.createNestApplication();
    app.useGlobalPipes(new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true, transform: true }));
    await app.init();
    prisma = app.get(PrismaService);
  }, 30_000);
  afterAll(async () => {
    try {
      if (prisma) {
        await prisma.adminAuditEvent.deleteMany({ where: { actorId: { in: users } } });
        await prisma.marketplaceListing.deleteMany({ where: { sellerId: { in: users } } });
        await prisma.user.deleteMany({ where: { id: { in: users } } });
        await prisma.catalogComponent.deleteMany({ where: { id: { in: components } } });
      }
    } finally {
      await app?.close();
      if (media) await rm(media, { recursive: true, force: true });
      if (previousMedia === undefined) delete process.env.LISTING_MEDIA_DIR;
      else process.env.LISTING_MEDIA_DIR = previousMedia;
    }
  }, 30_000);

  const server = () => app.getHttpServer();
  async function account(role: 'USER' | 'ADMIN' | 'OWNER', verified = true) {
    const email = 'delete-' + randomUUID() + '@example.com';
    const result = await request(server()).post('/auth/register')
      .send({ email, password, name: 'Deletion Test' }).expect(201);
    const id = result.body.user.id as string;
    users.push(id);
    await prisma.user.update({ where: { id }, data: { role, emailVerifiedAt: verified ? new Date() : null } });
    const signed = await request(server()).post('/auth/login').send({ email, password }).expect(201);
    return { id, email, auth: { Authorization: 'Bearer ' + signed.body.accessToken } };
  }
  const body = { currentPassword: password, confirmation: 'DELETE' };
  const remove = (auth: { Authorization: string }, id: string, data = body) =>
    request(server()).post('/users/' + id + '/delete').set(auth).send(data);
  const self = (auth: { Authorization: string }, data = body) =>
    request(server()).post('/auth/account/delete').set(auth).send(data);

  it('protects owner accounts and rejects non-owner deletion and invalid confirmations', async () => {
    const owner = await account('OWNER');
    const admin = await account('ADMIN');
    const user = await account('USER');
    const otherOwner = await account('OWNER');
    await self(owner.auth).expect(403);
    await remove(owner.auth, otherOwner.id).expect(403);
    await remove(admin.auth, user.id).expect(403);
    await remove(user.auth, admin.id).expect(403);
    await remove(owner.auth, user.id, { ...body, currentPassword: 'wrong' }).expect(403);
    await remove(owner.auth, user.id, { ...body, confirmation: 'NO' }).expect(400);
    expect(await prisma.user.count({ where: { id: { in: [owner.id, admin.id, user.id, otherOwner.id] } } })).toBe(4);
    await remove(owner.auth, admin.id).expect(200);
    expect(await prisma.user.findUnique({ where: { id: admin.id } })).toBeNull();
  }, 30_000);

  it('deletes an unverified target and linked data while preserving catalog and other users', async () => {
    const owner = await account('OWNER');
    const target = await account('USER', false);
    const other = await account('USER');
    const componentId = 'delete-test-' + randomUUID();
    components.push(componentId);
    await prisma.catalogComponent.create({ data: { id: componentId, name: 'Test catalog component' } });
    const listing = await prisma.marketplaceListing.create({ data: {
      sellerId: target.id, title: 'Test listing', description: 'Test', priceIls: 10,
      quantityAvailable: 1, itemCondition: 'Used', imageFiles: [randomUUID() + '.webp'],
    } });
    const dir = join(media, listing.id);
    await mkdir(dir);
    await writeFile(join(dir, listing.imageFiles[0]), 'test');
    await prisma.catalogFavorite.create({ data: { userId: target.id, componentId } });
    await prisma.catalogFavorite.create({ data: { userId: other.id, componentId } });
    await prisma.listingFavorite.create({ data: { userId: other.id, listingId: listing.id } });
    await prisma.profilePhoto.create({ data: { userId: target.id, kind: 'AVATAR', bytes: Buffer.from('test') } });
    await prisma.authVerification.create({ data: {
      userId: target.id, purpose: 'EMAIL_VERIFICATION', codeHash: 'a'.repeat(64), expiresAt: new Date(Date.now() + 60000),
    } });
    const response = await remove(owner.auth, target.id).expect(200);
    expect(response.body).toEqual({ deleted: true, cleanupPending: 0 });
    expect(await prisma.user.findUnique({ where: { id: target.id } })).toBeNull();
    expect(await prisma.marketplaceListing.findUnique({ where: { id: listing.id } })).toBeNull();
    expect(await prisma.listingFavorite.count({ where: { listingId: listing.id } })).toBe(0);
    expect(await prisma.catalogFavorite.count({ where: { userId: target.id } })).toBe(0);
    expect(await prisma.catalogFavorite.count({ where: { userId: other.id, componentId } })).toBe(1);
    expect(await prisma.profilePhoto.count({ where: { userId: target.id } })).toBe(0);
    expect(await prisma.authVerification.count({ where: { userId: target.id } })).toBe(0);
    expect(await prisma.catalogComponent.findUnique({ where: { id: componentId } })).not.toBeNull();
    await expect(access(dir)).rejects.toThrow();
    expect(await prisma.adminAuditEvent.count({ where: { actorId: owner.id, targetId: target.id, action: 'user.deleted' } })).toBe(1);
    await request(server()).get('/auth/me').set(target.auth).expect(401);
    await request(server()).get('/auth/me').set(owner.auth).expect(200);
  }, 30_000);

  it('allows verified users and admins to delete themselves with their own password', async () => {
    for (const role of ['USER', 'ADMIN'] as const) {
      const user = await account(role);
      await self(user.auth, { ...body, currentPassword: 'wrong' }).expect(403);
      await self(user.auth).expect(200);
      await request(server()).get('/auth/me').set(user.auth).expect(401);
      expect(await prisma.user.findUnique({ where: { id: user.id } })).toBeNull();
      expect(await prisma.adminAuditEvent.count({ where: { actorId: user.id, action: 'user.self_deleted' } })).toBe(1);
    }
  }, 30_000);
});
