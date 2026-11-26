import { randomUUID } from 'node:crypto';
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

  beforeAll(async () => {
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
  });

  afterAll(async () => {
    await app?.close();
  });

  it('enforces user, owner and catalog workflows end to end', async () => {
    const suffix = randomUUID().slice(0, 8);
    const ownerEmail = 'owner-' + suffix + '@example.com';
    const studentEmail = 'student-' + suffix + '@example.com';
    const password = 'VerySecure123';
    const ownerCreated = await request(app.getHttpServer())
      .post('/auth/register').send({
        name: 'First Owner', email: ownerEmail, password,
      }).expect(201);
    const studentCreated = await request(app.getHttpServer())
      .post('/auth/register').send({
        name: 'Student User', email: studentEmail, password,
      }).expect(201);

    const ownerId = ownerCreated.body.user.id;
    const studentId = studentCreated.body.user.id;
    expect(ownerCreated.body.user.role).toBe('USER');
    expect(studentCreated.body.user.role).toBe('USER');
    await prisma.user.update({
      where: { id: ownerId }, data: { role: Role.OWNER },
    });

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
    const users = await request(app.getHttpServer()).get('/users')
      .set(ownerAuth).expect(200);
    expect(users.body.items.some((x: { id: string }) => x.id === studentId)).toBe(true);
    expect(users.body.items[0]).not.toHaveProperty('passwordHash');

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
      .set(studentAuth).send({ name: 'Robotics' }).expect(403);
    const category = await request(app.getHttpServer())
      .post('/catalog/categories').set(ownerAuth)
      .send({ name: 'Robotics', sortOrder: 1 }).expect(201);
    const subcategory = await request(app.getHttpServer())
      .post('/catalog/subcategories').set(ownerAuth)
      .send({ name: 'Motors', categoryId: category.body.id }).expect(201);
    const componentId = 'motor-' + suffix;
    await request(app.getHttpServer())
      .post('/catalog/components').set(ownerAuth).send({
        id: componentId,
        name: 'NEMA 23 stepper motor',
        categoryId: category.body.id,
        subcategoryId: subcategory.body.id,
        priceNis: 150,
        supplierName: 'Tech supplier',
        description: 'Stepper motor for robotics',
        featured: true,
      }).expect(201);
    const imagePath = '/media/catalog/' + 'a'.repeat(64) + '.webp';
    await request(app.getHttpServer()).patch('/catalog/components/' + componentId)
      .set(ownerAuth).send({ imageUrl: imagePath }).expect(200);
    const imageRecord = await request(app.getHttpServer())
      .get('/catalog/components/' + componentId).expect(200);
    expect(imageRecord.body.imageUrl).toBe(imagePath);
    await request(app.getHttpServer()).patch('/catalog/components/' + componentId)
      .set(ownerAuth).send({ imageUrl: '/media/catalog/../secret' }).expect(400);

    // Linked categories cannot be deleted while still in use.
    await request(app.getHttpServer()).delete('/catalog/categories/' + category.body.id)
      .set(ownerAuth).expect(409);
    await request(app.getHttpServer()).delete('/catalog/subcategories/' + subcategory.body.id)
      .set(ownerAuth).expect(409);
    await request(app.getHttpServer()).patch('/catalog/categories/' + category.body.id)
      .set(ownerAuth).send({ name: 'Robotics Parts' }).expect(200);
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
        itemCondition: 'used',
        status: 'APPROVED',
        sellerId: ownerId,
      }).expect(400);
    expect(rejectedFields.body.statusCode).toBe(400);
    const listing = await request(app.getHttpServer()).post('/marketplace')
      .set(studentAuth).send({
        title: 'Stepper for sale',
        description: 'Used but working stepper motor',
        priceIls: 120,
        quantityAvailable: 1,
        itemCondition: 'used',
      }).expect(201);
    expect(listing.body.status).toBe('PENDING');
    const before = await request(app.getHttpServer()).get('/marketplace/approved').expect(200);
    expect(before.body.items.some((x: { id: string }) => x.id === listing.body.id))
      .toBe(false);
    await request(app.getHttpServer()).get('/marketplace/pending')
      .set(studentAuth).expect(403);
    await request(app.getHttpServer()).patch('/marketplace/' + listing.body.id + '/review')
      .set(ownerAuth).send({ status: 'APPROVED' }).expect(200);
    const after = await request(app.getHttpServer()).get('/marketplace/approved').expect(200);
    expect(after.body.items.some((x: { id: string }) => x.id === listing.body.id))
      .toBe(true);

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
      .delete('/catalog/subcategories/' + subcategory.body.id).set(ownerAuth).expect(200);
    await request(app.getHttpServer())
      .delete('/catalog/categories/' + category.body.id).set(ownerAuth).expect(200);
  });
});
