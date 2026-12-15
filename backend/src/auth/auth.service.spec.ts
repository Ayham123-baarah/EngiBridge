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

describe('AuthService entry',()=>{
  it('checks normalized username availability without returning account information',async()=>{
    const {service,findUnique}=fixture();
    findUnique.mockResolvedValueOnce(null).mockResolvedValueOnce({id});
    expect(await service.usernameAvailable('Engineer.1')).toEqual({available:true});
    expect(await service.usernameAvailable('Engineer.1')).toEqual({available:false});
    expect(findUnique).toHaveBeenLastCalledWith({where:{username:'engineer.1'},select:{id:true}});
  });
  it('signs in with email or username using the same credentials check',async()=>{
    const passwordHash=await argon2.hash('Test1234');
    const findUnique=vi.fn().mockResolvedValue({id,name:'Student',email:'s@example.com',role:'USER',status:'ACTIVE',tokenVersion:0,passwordHash});
    const prisma={user:{findUnique}} as unknown as PrismaService;
    const jwt={signAsync:vi.fn().mockResolvedValue('token')} as unknown as JwtService;
    const service=new AuthService(prisma,jwt);
    expect(await service.login({email:'@Engineer.1',password:'Test1234'})).toMatchObject({accessToken:'token'});
    expect(findUnique).toHaveBeenLastCalledWith({where:{username:'engineer.1'}});
    await service.login({email:'S@example.com',password:'Test1234'});
    expect(findUnique).toHaveBeenLastCalledWith({where:{email:'s@example.com'}});
    await expect(service.login({email:'engineer.1',password:'wrong'})).rejects.toThrow('Invalid email, username or password');
  });
});
