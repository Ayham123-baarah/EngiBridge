import { Test, type TestingModule } from '@nestjs/testing';
import { vi, describe, beforeEach, expect, it } from 'vitest';
import { PrismaService } from '../prisma/prisma.service.js';
import { UsersService } from './users.service.js';

describe('UsersService', () => {
  let service: UsersService;
  const findMany = vi.fn();

  beforeEach(async () => {
    findMany.mockReset();
    const module: TestingModule = await Test.createTestingModule({
      providers: [
        UsersService,
        { provide: PrismaService, useValue: { user: { findMany } } },
      ],
    }).compile();
    service = module.get(UsersService);
  });

  it('returns safe fields without password hashes', async () => {
    findMany.mockResolvedValueOnce([{ id: 'user-id', name: 'Test User' }]);
    await expect(service.getUsers()).resolves.toEqual([
      { id: 'user-id', name: 'Test User' },
    ]);
    expect(findMany).toHaveBeenCalledWith({
      select: {
        id: true,
        name: true,
        email: true,
        role: true,
        createdAt: true,
      },
    });
  });
});
