import { randomUUID } from 'node:crypto';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import sharp from 'sharp';
import { Test, type TestingModule } from '@nestjs/testing';
import { INestApplication, ValidationPipe } from '@nestjs/common';
import request from 'supertest';
import type { App } from 'supertest/types.js';
import { AppModule } from '../src/app.module.js';
import { PrismaService } from '../src/prisma/prisma.service.js';
import { Role } from '../src/generated/prisma/client.js';

describe('Authentication, roles and catalog (e2e with PostgreSQL)', () => {
  let app: INestApplication<App>;
  let prisma: PrismaService;
  let mediaDirectory: string;
  const previousMediaDirectory = process.env.LISTING_MEDIA_DIR;
  const fixtureUsers: string[] = [];
  const fixtureCategories: number[] = [];
  const fixtureComponents: string[] = [];

  beforeAll(async () => {
    mediaDirectory = await mkdtemp(join(tmpdir(), 'engibridge-listings-'));
    process.env.LISTING_MEDIA_DIR = mediaDirectory;
    const fixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();
    app = fixture.createNestApplication();
    app.useGlobalPipes(new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
    }));
    await app.init();
    prisma = app.get(PrismaService);
  }, 30_000);

  afterAll(async () => {
    try {
      if (prisma) {
        // Remove only this test's fixtures, including after failed assertions.
        await prisma.adminAuditEvent.deleteMany({ where: { actorId: { in: fixtureUsers } } });
        await prisma.marketplaceListing.deleteMany({ where: { sellerId: { in: fixtureUsers } } });
        await prisma.catalogComponent.deleteMany({ where: { id: { in: fixtureComponents } } });
        await prisma.catalogSubcategory.deleteMany({ where: { categoryId: { in: fixtureCategories } } });
        await prisma.catalogCategory.deleteMany({ where: { id: { in: fixtureCategories } } });
        await prisma.user.deleteMany({ where: { id: { in: fixtureUsers } } });
      }
    } finally {
      await app?.close();
      if (mediaDirectory) await rm(mediaDirectory, { recursive: true, force: true });
      if (previousMediaDirectory === undefined) delete process.env.LISTING_MEDIA_DIR;
      else process.env.LISTING_MEDIA_DIR = previousMediaDirectory;
    }
  }, 30_000);

  it('enforces user, owner and catalog workflows end to end', async () => {
    const suffix = randomUUID().slice(0, 8);
    const ownerEmail = 'owner-' + suffix + '@example.com';
    const studentEmail = 'student-' + suffix + '@example.com';
    const password = 'VerySecure123';
    const ownerCreated = await request(app.getHttpServer())
      .post('/auth/register').send({
        name: 'First Owner', email: ownerEmail, password,
      }).expect(201);
    fixtureUsers.push(ownerCreated.body.user.id);
    const studentCreated = await request(app.getHttpServer())
      .post('/auth/register').send({
        name: 'Student User', email: studentEmail, password,
      }).expect(201);

    fixtureUsers.push(studentCreated.body.user.id);
    const ownerId = ownerCreated.body.user.id;
    const studentId = studentCreated.body.user.id;
    expect(ownerCreated.body.user.role).toBe('USER');
    expect(studentCreated.body.user.role).toBe('USER');
    await prisma.user.update({
      where: { id: ownerId }, data: { role: Role.OWNER, emailVerifiedAt: new Date() },
    });

    await prisma.user.update({ where: { id: studentId }, data: { emailVerifiedAt: new Date() } });

    const login = (email: string, pass: string) =>
      request(app.getHttpServer())
        .post('/auth/login').send({ email, password: pass });
    const ownerLogin = await login(ownerEmail, password).expect(201);
    const studentLogin = await login(studentEmail, password).expect(201);
    const ownerAuth = { Authorization: 'Bearer ' + ownerLogin.body.accessToken };
    const studentAuth = { Authorization: 'Bearer ' + studentLogin.body.accessToken };

    await request(app.getHttpServer()).get('/auth/me')
      .set(studentAuth).expect(200);
    await request(app.getHttpServer()).get('/users')
      .set(studentAuth).expect(403);
    await request(app.getHttpServer()).get('/administration/overview').set(studentAuth).expect(403);
    const dashboard = await request(app.getHttpServer()).get('/administration/overview').set(ownerAuth).expect(200);
    expect(dashboard.body.history).toHaveLength(90);
    expect(dashboard.body.history.at(-1).users).toBeGreaterThanOrEqual(2);
    expect(dashboard.body.reports).toBeGreaterThanOrEqual(0);
    expect(dashboard.body.recent.every((row:Record<string,unknown>)=>!('email' in row)&&!('passwordHash' in row))).toBe(true);
    const users = await request(app.getHttpServer()).get('/users')
      .set(ownerAuth).expect(200);
    expect(users.body.items.some((x: { id: string }) => x.id === studentId)).toBe(true);
    expect(users.body.items[0]).not.toHaveProperty('passwordHash');
    expect(users.body.items[0]).toHaveProperty('username');
    expect(users.body.items[0]).toHaveProperty('emailVerifiedAt');
    const detailsPath = '/users/' + studentId + '/details';
    await request(app.getHttpServer()).get(detailsPath).set(studentAuth).expect(403);
    const accountDetails = await request(app.getHttpServer()).get(detailsPath).set(ownerAuth).expect(200);
    expect(accountDetails.body.id).toBe(studentId);
    expect(accountDetails.body).not.toHaveProperty('passwordHash');
    expect(accountDetails.body).not.toHaveProperty('tokenVersion');
    expect(accountDetails.body).not.toHaveProperty('sentMessages');
    expect(accountDetails.body._count).toHaveProperty('purchases');
    expect(accountDetails.body.activity).toBeInstanceOf(Array);

    await request(app.getHttpServer())
      .patch('/users/' + studentId + '/role').set(studentAuth)
      .send({ role: 'OWNER' }).expect(403);
    await request(app.getHttpServer())
      .patch('/users/' + studentId + '/role').set(ownerAuth)
      .send({ role: 'OWNER' }).expect(403);
    await request(app.getHttpServer())
      .patch('/users/' + studentId + '/role').set(ownerAuth)
      .send({ role: 'ADMIN' }).expect(200);

    // Role on the existing student's JWT should refresh from PostgreSQL.
    await request(app.getHttpServer()).get('/users')
      .set(studentAuth).expect(200);
    await request(app.getHttpServer())
      .patch('/users/' + studentId + '/role').set(ownerAuth)
      .send({ role: 'USER' }).expect(200);
    await request(app.getHttpServer()).get('/users')
      .set(studentAuth).expect(403);

    // Only ADMIN/OWNER may mutate supplier catalog.
    await request(app.getHttpServer()).post('/catalog/categories')
      .set(studentAuth).send({ name: 'Robotics ' + suffix }).expect(403);
    const category = await request(app.getHttpServer())
      .post('/catalog/categories').set(ownerAuth)
      .send({ name: 'Robotics ' + suffix, sortOrder: 1 }).expect(201);
    fixtureCategories.push(category.body.id);
    const subcategory = await request(app.getHttpServer())
      .post('/catalog/subcategories').set(ownerAuth)
      .send({ name: 'Motors', categoryId: category.body.id }).expect(201);
    const componentId = 'motor-' + suffix;
    fixtureComponents.push(componentId);
    await request(app.getHttpServer())
      .post('/catalog/components').set(ownerAuth).send({
        id: componentId,
        name: 'NEMA 23 stepper motor',
        categoryId: category.body.id,
        subcategoryId: subcategory.body.id,
        priceNis: 150,
        supplierName: 'Tech supplier',
        description: 'Stepper motor for robotics',
        specifications: ['Frame: NEMA 23'],
        datasheetUrl: 'https://example.com/motor.pdf',
        featured: true,
      }).expect(201);
    const imagePath = '/media/catalog/' + 'a'.repeat(64) + '.webp';
    await request(app.getHttpServer()).patch('/catalog/components/' + componentId)
      .set(ownerAuth).send({ imageUrl: imagePath }).expect(200);
    const imageRecord = await request(app.getHttpServer())
      .get('/catalog/components/' + componentId).expect(200);
    expect(imageRecord.body.imageUrl).toBe(imagePath);
    expect(imageRecord.body.specifications).toEqual(['Frame: NEMA 23']);
    expect(imageRecord.body.datasheetUrl).toBe('https://example.com/motor.pdf');
    await request(app.getHttpServer()).patch('/catalog/components/' + componentId)
      .set(ownerAuth).send({ specifications: ['invalid'] }).expect(400);
    await request(app.getHttpServer()).patch('/catalog/components/' + componentId)
      .set(ownerAuth).send({ datasheetUrl: 'http://example.com/file.pdf' }).expect(400);
    await request(app.getHttpServer()).patch('/catalog/components/' + componentId)
      .set(ownerAuth).send({ specifications: [], datasheetUrl: null }).expect(200);
    await request(app.getHttpServer()).patch('/catalog/components/' + componentId)
      .set(ownerAuth).send({ imageUrl: '/media/catalog/../secret' }).expect(400);

    // Favorites are private, idempotent and tied to a real product.
    const favorite = { kind: 'catalog', id: componentId, saved: true };
    await request(app.getHttpServer()).get('/favorites').expect(401);
    await request(app.getHttpServer()).put('/favorites').send(favorite).expect(401);
    await request(app.getHttpServer()).put('/favorites').set(studentAuth)
      .send({ ...favorite, userId: ownerId }).expect(400);
    await request(app.getHttpServer()).put('/favorites').set(studentAuth)
      .send({ ...favorite, id: 'missing-' + suffix }).expect(404);
    await request(app.getHttpServer()).put('/favorites').set(studentAuth)
      .send({ kind: 'listing', id: randomUUID(), saved: true }).expect(404);
    for (let i = 0; i < 2; i++) {
      await request(app.getHttpServer()).put('/favorites').set(studentAuth)
        .send(favorite).expect(200);
    }
    const saved = await request(app.getHttpServer()).get('/favorites').set(studentAuth).expect(200);
    expect(saved.body.items).toHaveLength(1);
    expect(saved.body.items[0]).toMatchObject({ kind: 'catalog', id: componentId });
    const privateList = await request(app.getHttpServer()).get('/favorites').set(ownerAuth).expect(200);
    expect(privateList.body.items).toEqual([]);
    await request(app.getHttpServer()).put('/favorites').set(ownerAuth)
      .send({ ...favorite, saved: false }).expect(200);
    expect(await prisma.catalogFavorite.count({ where: { userId: studentId, componentId } })).toBe(1);
    await request(app.getHttpServer()).put('/favorites').set(studentAuth)
      .send({ ...favorite, saved: false }).expect(200);
    expect(await prisma.catalogFavorite.count({ where: { userId: studentId, componentId } })).toBe(0);

    // Linked categories cannot be deleted while still in use.
    await request(app.getHttpServer()).delete('/catalog/categories/' + category.body.id)
      .set(ownerAuth).expect(409);
    await request(app.getHttpServer()).delete('/catalog/subcategories/' + subcategory.body.id)
      .set(ownerAuth).expect(409);
    await request(app.getHttpServer()).patch('/catalog/categories/' + category.body.id)
      .set(ownerAuth).send({ name: 'Robotics Parts ' + suffix }).expect(200);
    await request(app.getHttpServer()).patch('/catalog/subcategories/' + subcategory.body.id)
      .set(ownerAuth).send({ name: 'Stepper Motors' }).expect(200);

    const publicProducts = await request(app.getHttpServer())
      .get('/catalog/components').expect(200);
    expect(publicProducts.body.items.some((x: { id: string }) =>
      x.id === componentId)).toBe(true);
    await request(app.getHttpServer()).patch('/catalog/components/' + componentId)
      .set(ownerAuth).send({ priceNis: 180 }).expect(200);

    // Seller cannot choose review status or another seller ID.
    const rejectedFields = await request(app.getHttpServer()).post('/marketplace')
      .set(studentAuth).send({
        title: 'Stepper for sale',
        description: 'Used but working stepper motor',
        priceIls: 120,
        quantityAvailable: 1,
        itemCondition: 'used', categoryId: category.body.id, subcategoryId: subcategory.body.id,
        status: 'APPROVED',
        sellerId: ownerId,
      }).expect(400);
    expect(rejectedFields.body.statusCode).toBe(400);
    const listingDetails = {
        title: 'Stepper for sale',
        description: 'Used but working stepper motor',
        priceIls: 120,
        quantityAvailable: 1,
        itemCondition: 'used', categoryId: category.body.id, subcategoryId: subcategory.body.id,
        specifications: ['Current: 2 A'],
    };
    await request(app.getHttpServer()).post('/marketplace').set(studentAuth).send(listingDetails).expect(400);
    const firstPhoto = await sharp({ create: { width: 24, height: 16, channels: 3, background: '#26a8a1' } }).png().toBuffer();
    const listing = await request(app.getHttpServer()).post('/marketplace/with-images').set(studentAuth)
      .field('details', JSON.stringify(listingDetails)).attach('images', firstPhoto, 'motor.png').expect(201);
    expect(listing.body.specifications).toEqual(['Current: 2 A']);
    expect(listing.body.status).toBe('PENDING');
    expect(listing.body.categoryId).toBe(category.body.id);
    expect(listing.body.subcategoryId).toBe(subcategory.body.id);
    const categoryTest = { title: 'Test category listing', description: 'Valid test description',
      priceIls: 20, quantityAvailable: 1, itemCondition: 'used', categoryId: category.body.id };
    await request(app.getHttpServer()).post('/marketplace').set(studentAuth)
      .send(categoryTest).expect(400);
    const otherCategory = await request(app.getHttpServer()).post('/catalog/categories').set(ownerAuth)
      .send({ name: 'Different Category ' + suffix }).expect(201);
    fixtureCategories.push(otherCategory.body.id);
    await request(app.getHttpServer()).post('/marketplace').set(studentAuth)
      .send({ ...categoryTest, categoryId: otherCategory.body.id, subcategoryId: subcategory.body.id }).expect(400);
    await request(app.getHttpServer()).delete('/catalog/categories/' + otherCategory.body.id)
      .set(ownerAuth).expect(200);
    const before = await request(app.getHttpServer()).get('/marketplace/approved').expect(200);
    expect(before.body.items.some((x: { id: string }) => x.id === listing.body.id))
      .toBe(false);
    await request(app.getHttpServer()).get('/marketplace/pending')
      .set(studentAuth).expect(403);
    await request(app.getHttpServer()).patch('/marketplace/' + listing.body.id + '/review')
      .set(ownerAuth).send({ status: 'APPROVED', revision: 0 }).expect(200);
    const after = await request(app.getHttpServer()).get('/marketplace/approved').expect(200);
    expect(after.body.items.some((x: { id: string }) => x.id === listing.body.id))
      .toBe(true);

    const contactPath = '/marketplace/' + listing.body.id + '/contact';
    await request(app.getHttpServer()).get(contactPath).expect(401);
    const privateContact = await request(app.getHttpServer()).get(contactPath).set(ownerAuth).expect(200);
    expect(privateContact.body.whatsappNumber).toBeNull();
    await request(app.getHttpServer()).patch('/auth/me/contact').set(studentAuth)
      .send({ whatsappNumber: null, shareWhatsapp: true }).expect(400);
    await request(app.getHttpServer()).patch('/auth/me/contact').set(studentAuth)
      .send({ whatsappNumber: 'bad', shareWhatsapp: true }).expect(400);
    await request(app.getHttpServer()).patch('/auth/me/contact').set(studentAuth)
      .send({ whatsappNumber: '+12025550123', shareWhatsapp: true }).expect(200);
    const shared = await request(app.getHttpServer()).get(contactPath).set(ownerAuth).expect(200);
    expect(shared.body).toEqual({ sellerName: 'Student User', isOwnListing: false, whatsappNumber: '+12025550123' });
    const own = await request(app.getHttpServer()).get(contactPath).set(studentAuth).expect(200);
    expect(own.body.isOwnListing).toBe(true);
    expect(own.body.whatsappNumber).toBeNull();
    const feedWithContact = await request(app.getHttpServer()).get('/marketplace/approved').expect(200);
    expect(JSON.stringify(feedWithContact.body)).not.toContain('+12025550123');
    await request(app.getHttpServer()).patch('/auth/me/contact').set(studentAuth)
      .send({ whatsappNumber: '+12025550123', shareWhatsapp: false }).expect(200);
    const hidden = await request(app.getHttpServer()).get(contactPath).set(ownerAuth).expect(200);
    expect(hidden.body.whatsappNumber).toBeNull();

    // Profile identity is editable only by the authenticated account.
    const profilePath = '/profiles/' + studentId;
    const profileBody = { bio: 'Embedded systems enthusiast', university: 'Test university',
      major: 'Computer Engineering', skills: ['C++', ' Arduino ', 'C++'], githubUsername: 'test-user' };
    await request(app.getHttpServer()).get(profilePath).expect(401);
    await request(app.getHttpServer()).patch('/profiles/me').set(studentAuth)
      .send({ ...profileBody, role: 'OWNER' }).expect(400);
    await request(app.getHttpServer()).patch('/profiles/me').set(studentAuth)
      .send({ ...profileBody, githubUsername: 'https://evil.example' }).expect(400);
    const updatedProfile = await request(app.getHttpServer()).patch('/profiles/me').set(studentAuth)
      .send(profileBody).expect(200);
    expect(updatedProfile.body.skills).toEqual(['C++', 'Arduino']);
    const viewProfile = await request(app.getHttpServer()).get(profilePath).set(ownerAuth).expect(200);
    expect(viewProfile.body.bio).toBe(profileBody.bio);
    expect(viewProfile.body.listings.some((x: { id: string }) => x.id === listing.body.id)).toBe(true);
    for (const field of ['email', 'passwordHash', 'role', 'whatsappNumber', 'tokenVersion']) {
      expect(viewProfile.body).not.toHaveProperty(field);
    }
    const avatar = await sharp({ create: { width: 24, height: 24, channels: 3,
      background: '#26a8a1' } }).png().toBuffer();
    await request(app.getHttpServer()).post('/profiles/me/photos/avatar').set(studentAuth)
      .attach('photo', Buffer.from('bad'), 'bad.png').expect(400);
    const uploadedAvatar = await request(app.getHttpServer()).post('/profiles/me/photos/avatar').set(studentAuth)
      .attach('photo', avatar, 'avatar.png').expect(201);
    const avatarPath = uploadedAvatar.body.avatarUrl as string;
    await request(app.getHttpServer()).get(avatarPath).expect('Content-Type', /image\/webp/).expect(200);
    await request(app.getHttpServer()).delete('/profiles/me/photos/avatar').set(studentAuth).expect(200);
    await request(app.getHttpServer()).get(avatarPath).expect(404);

    // Image-bearing listings must stay private until approval.
    const photo = await sharp({ create: { width: 24, height: 16, channels: 3,
      background: '#26a8a1' } }).png().toBuffer();
    const details = JSON.stringify({
      title: 'Motor with photos', description: 'Working motor with two photographs',
      priceIls: 35, quantityAvailable: 1, itemCondition: 'used',
      categoryId: category.body.id, subcategoryId: subcategory.body.id,
    });
    const upload = () => request(app.getHttpServer()).post('/marketplace/with-images');
    await upload().field('details', details).attach('images', photo, 'test.png').expect(401);
    await upload().set(studentAuth).field('details', details)
      .attach('images', Buffer.from('invalid'), 'fake.png').expect(400);
    await upload().set(studentAuth).field('details', JSON.stringify({
      ...JSON.parse(details), status: 'APPROVED',
    })).attach('images', photo, 'test.png').expect(400);
    const withPhotos = await upload().set(studentAuth).field('details', details)
      .attach('images', photo, 'first.png').attach('images', photo, 'second.png').expect(201);
    expect(withPhotos.body.status).toBe('PENDING');
    expect(withPhotos.body.categoryId).toBe(category.body.id);
    expect(withPhotos.body.subcategoryId).toBe(subcategory.body.id);
    const privatePaths: string[] = withPhotos.body.imageUrls;
    expect(privatePaths).toHaveLength(2);
    expect(privatePaths[0]).not.toBe(privatePaths[1]);
    const publicPath = privatePaths[0].replace('/private-images/', '/images/');
    await request(app.getHttpServer()).get(publicPath).expect(404);
    await request(app.getHttpServer()).get(privatePaths[0]).expect(401);
    await request(app.getHttpServer()).get(privatePaths[0]).set(studentAuth)
      .expect('Content-Type', /image\/webp/).expect(200);
    await request(app.getHttpServer()).get(privatePaths[0]).set(ownerAuth).expect(200);
    const otherEmail = 'other-' + suffix + '@example.com';
    const otherCreated = await request(app.getHttpServer()).post('/auth/register')
      .send({ name: 'Other Student', email: otherEmail, password }).expect(201);
    fixtureUsers.push(otherCreated.body.user.id);
    await prisma.user.update({ where: { email: otherEmail }, data: { emailVerifiedAt: new Date() } });
    const other = await login(otherEmail, password).expect(201);
    await request(app.getHttpServer()).get(privatePaths[0])
      .set({ Authorization: 'Bearer ' + other.body.accessToken }).expect(404);
    const pendingPhotos = await request(app.getHttpServer()).get('/marketplace/pending')
      .set(ownerAuth).expect(200);
    expect(pendingPhotos.body.items.find((x: { id: string }) => x.id === withPhotos.body.id).imageUrls)
      .toEqual(privatePaths);
    await request(app.getHttpServer()).patch('/marketplace/' + withPhotos.body.id + '/review')
      .set(ownerAuth).send({ status: 'APPROVED', revision: 0 }).expect(200);
    await request(app.getHttpServer()).get(publicPath)
      .expect('Cache-Control', 'no-store').expect('Content-Type', /image\/webp/).expect(200);
    const publicPhotos = await request(app.getHttpServer()).get('/marketplace/approved').expect(200);
    expect(publicPhotos.body.items.find((x: { id: string }) => x.id === withPhotos.body.id).imageUrls)
      .toEqual(privatePaths.map(p => p.replace('/private-images/', '/images/')));

    // Lifecycle: ownership, edit/re-review, stale moderation, sale and archive.
    const editBody = { ...categoryTest, subcategoryId: subcategory.body.id, revision: 1 };
    const otherAuth = { Authorization: 'Bearer ' + other.body.accessToken };
    const listingPath = '/marketplace/' + listing.body.id;
    await request(app.getHttpServer()).patch(listingPath).set(otherAuth).send(editBody).expect(404);
    await request(app.getHttpServer()).patch(listingPath).set(studentAuth).send(editBody).expect(200);
    const afterEdit = await request(app.getHttpServer()).get('/marketplace/approved').expect(200);
    expect(afterEdit.body.items.some((x: { id: string }) => x.id === listing.body.id)).toBe(false);
    await request(app.getHttpServer()).patch(listingPath + '/review').set(ownerAuth)
      .send({ status: 'APPROVED', revision: 1 }).expect(409);
    await request(app.getHttpServer()).patch(listingPath + '/review').set(ownerAuth)
      .send({ status: 'APPROVED', revision: 2 }).expect(200);
    await request(app.getHttpServer()).patch(listingPath + '/sold').set(studentAuth)
      .send({ revision: 3 }).expect(200);
    await request(app.getHttpServer()).get(contactPath).set(ownerAuth).expect(404);
    const profileAfterSale = await request(app.getHttpServer()).get(profilePath).set(ownerAuth).expect(200);
    expect(profileAfterSale.body.listings.some((x: { id: string }) => x.id === listing.body.id)).toBe(false);
    const soldFeed = await request(app.getHttpServer()).get('/marketplace/approved').expect(200);
    expect(soldFeed.body.items.some((x: { id: string }) => x.id === listing.body.id)).toBe(false);
    await request(app.getHttpServer()).patch(listingPath + '/archive').set(studentAuth)
      .send({ revision: 4 }).expect(200);
    const mineAfterArchive = await request(app.getHttpServer()).get('/marketplace/mine').set(studentAuth).expect(200);
    expect(mineAfterArchive.body.items.some((x: { id: string }) => x.id === listing.body.id)).toBe(false);

    await request(app.getHttpServer()).get('/administration/audit').set(otherAuth).expect(403);
    const history = await request(app.getHttpServer()).get('/administration/audit?kind=review').set(ownerAuth).expect(200);
    const decisions = history.body.items.filter((x: { targetId: string }) => x.targetId === listing.body.id);
    expect(decisions).toHaveLength(2);
    expect(decisions.every((x: { actorId: string; action: string }) =>
      x.actorId === ownerId && x.action === 'listing.approved')).toBe(true);
    expect(decisions.every((x: { targetName: string }) => x.targetName.length > 0)).toBe(true);
    const filtered = await request(app.getHttpServer()).get('/administration/audit')
      .query({ action: 'listing.approved', actor: ownerId, q: listing.body.id }).set(ownerAuth).expect(200);
    expect(filtered.body.items).toHaveLength(2);
    await request(app.getHttpServer()).get('/administration/audit').query({ from: 'invalid' }).set(ownerAuth).expect(400);
    await request(app.getHttpServer()).get('/administration/taxonomy-counts').set(otherAuth).expect(403);
    const counts = await request(app.getHttpServer()).get('/administration/taxonomy-counts').set(ownerAuth).expect(200);
    expect(counts.body.categories.find((x: { id: number }) => x.id === category.body.id)._count.listings).toBeGreaterThan(0);
    const audit = await request(app.getHttpServer()).get('/administration/audit').set(ownerAuth).expect(200);
    expect(audit.body.items.some((x: { action: string; targetId: string }) =>
      x.action === 'user.role' && x.targetId === studentId)).toBe(true);

    // Immediate account suspension prevents existing JWT and password login.
    await request(app.getHttpServer()).patch('/users/' + studentId + '/status')
      .set(ownerAuth).send({ status: 'SUSPENDED' }).expect(200);
    await request(app.getHttpServer()).get('/auth/me')
      .set(studentAuth).expect(401);
    await login(studentEmail, password).expect(401);
    await request(app.getHttpServer()).patch('/users/' + studentId + '/status')
      .set(ownerAuth).send({ status: 'ACTIVE' }).expect(200);

    const recovered = await login(studentEmail, password).expect(201);
    const recoveredAuth = { Authorization: 'Bearer ' + recovered.body.accessToken };
    await request(app.getHttpServer()).patch('/auth/password').set(recoveredAuth)
      .send({ currentPassword: password, newPassword: 'Different123' }).expect(200);
    await request(app.getHttpServer()).get('/auth/me').set(recoveredAuth).expect(401);
    await login(studentEmail, password).expect(401);
    const changed = await login(studentEmail, 'Different123').expect(201);
    const changedAuth = { Authorization: 'Bearer ' + changed.body.accessToken };
    await request(app.getHttpServer()).post('/auth/logout')
      .set(changedAuth).expect(201);
    await request(app.getHttpServer()).get('/auth/me')
      .set(changedAuth).expect(401);

    await request(app.getHttpServer())
      .delete('/catalog/components/' + componentId).set(ownerAuth).expect(200);
    await request(app.getHttpServer())
      .delete('/catalog/subcategories/' + subcategory.body.id).set(ownerAuth).expect(409);
    await request(app.getHttpServer())
      .delete('/catalog/categories/' + category.body.id).set(ownerAuth).expect(409);
    // The database is disposable. Remove only the two fixtures before catalog cleanup.
    await prisma.marketplaceListing.deleteMany({ where: { id: { in: [listing.body.id, withPhotos.body.id] } } });
    await request(app.getHttpServer())
      .delete('/catalog/subcategories/' + subcategory.body.id).set(ownerAuth).expect(200);
    await request(app.getHttpServer())
      .delete('/catalog/categories/' + category.body.id).set(ownerAuth).expect(200);
  }, 30_000);
});
