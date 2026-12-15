import { describe, expect, it, vi } from 'vitest';
import { AuthService } from './auth.service.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { JwtService } from '@nestjs/jwt';
import * as argon2 from 'argon2';

const id = 'e4d4ed58-50c4-496c-b0d5-b52312ae5b88';

function fixture() {
  const findUnique = vi.fn();
  const update = vi.fn();
  const prisma = { user: { findUnique, update } } as unknown as PrismaService;
  const service = new AuthService(prisma, {} as JwtService);
  return { service, findUnique, update };
}

describe('AuthService profile', () => {
  it('returns only safe profile fields', async () => {
    const { service, findUnique } = fixture();
    findUnique.mockResolvedValue({ id, name: 'Student', email: 's@example.com', role: 'USER' });
    expect(await service.getProfile(id)).toEqual({
      id, name: 'Student', email: 's@example.com', role: 'USER',
    });
    expect(findUnique).toHaveBeenCalledWith({
      where: { id },
      select: { id: true, name: true, email: true, role: true },
    });
  });

  it('updates only the authenticated account name', async () => {
    const { service, update } = fixture();
    update.mockResolvedValue({ id, name: 'Updated', email: 's@example.com', role: 'USER' });
    await expect(service.updateProfile(id, { name: '  Updated  ' })).resolves.toMatchObject({ name: 'Updated' });
    expect(update).toHaveBeenCalledWith({
      where: { id },
      data: { name: 'Updated' },
      select: { id: true, name: true, email: true, role: true },
    });
  });

  it('rejects whitespace-only names', async () => {
    const { service, update } = fixture();
    await expect(service.updateProfile(id, { name: '   ' })).rejects.toThrow();
    expect(update).not.toHaveBeenCalled();
  });
});

describe('AuthService login identifiers', () => {
  it('authenticates the same account by email or username', async () => {
    const passwordHash = await argon2.hash('Example123');
    const findUnique = vi.fn().mockResolvedValue({id, name:'Student', email:'s@example.com',
      username:'engineer.1', role:'USER', status:'ACTIVE', tokenVersion:0, passwordHash});
    const service = new AuthService({user:{findUnique}} as unknown as PrismaService,
      {signAsync:vi.fn().mockResolvedValue('signed-token')} as unknown as JwtService);
    for (const identifier of ['Engineer.1', '@ENGINEER.1']) {
      expect(await service.login({email:identifier,password:'Example123'})).toMatchObject({accessToken:'signed-token'});
      expect(findUnique).toHaveBeenLastCalledWith({where:{username:'engineer.1'}});
    }
    await service.login({email:'S@example.com',password:'Example123'});
    expect(findUnique).toHaveBeenLastCalledWith({where:{email:'s@example.com'}});
    await expect(service.login({email:'engineer.1',password:'wrong'})).rejects.toThrow('Invalid email, username or password');
  });
});
