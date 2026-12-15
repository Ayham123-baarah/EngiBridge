import { describe, expect, it, vi } from 'vitest';
import { PrismaService } from '../prisma/prisma.service.js';
import { Role, AccountStatus } from '../generated/prisma/client.js';
import { UsersService } from './users.service.js';

const actor = { sub: 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d3', role: 'OWNER' };
const other = 'a6e6355b-c3a7-48c9-86e0-7ea57c6965d4';

function fixture() {
  const findMany = vi.fn();
  const findUnique = vi.fn();
  const update = vi.fn();
  const prisma = { user: { findMany, findUnique, update }, marketplaceOrder: { findMany: vi.fn().mockResolvedValue([]) } } as unknown as PrismaService;
  return { service: new UsersService(prisma), findMany, findUnique, update };
}

describe('UsersService', () => {
  it('returns only safe fields without passwords', async () => {
    const { service, findMany } = fixture();
    findMany.mockResolvedValue([]);
    await expect(service.getUsers()).resolves.toEqual([]);
    expect(findMany).toHaveBeenCalledWith({
      select: {
        id: true, name: true, email: true, username: true, emailVerifiedAt: true, role: true, status: true, createdAt: true,
        photos: { where: { kind: 'AVATAR' }, select: { version: true } },
      },
      orderBy: { createdAt: 'desc' },
    });
  });

  it('rejects details for a missing account', async () => {
    const { service, findUnique } = fixture();
    findUnique.mockResolvedValue(null);
    await expect(service.getDetails(other)).rejects.toThrow('User not found');
  });

  it('allows OWNER to promote an ordinary user to ADMIN', async () => {
    const { service, findUnique, update } = fixture();
    findUnique.mockResolvedValue({ id: other, role: 'USER' });
    update.mockResolvedValue({ id: other, role: 'ADMIN' });
    await expect(service.changeRole(actor, other, Role.ADMIN)).resolves.toMatchObject({ role: 'ADMIN' });
    expect(update).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: other }, data: { role: 'ADMIN' },
    }));
  });

  it('blocks OWNER grant through API', async () => {
    const { service, findUnique, update } = fixture();
    findUnique.mockResolvedValue({ id: other, role: 'USER' });
    await expect(service.changeRole(actor, other, Role.OWNER)).rejects.toThrow('Cannot assign OWNER');
    expect(update).not.toHaveBeenCalled();
  });

  it('blocks admin from changing roles', async () => {
    const { service, update } = fixture();
    await expect(service.changeRole({ ...actor, role: 'ADMIN' }, other, Role.ADMIN))
      .rejects.toThrow('Only OWNER');
    expect(update).not.toHaveBeenCalled();
  });

  it('prevents self-suspension and suspension of OWNER', async () => {
    const { service, findUnique, update } = fixture();
    findUnique.mockResolvedValueOnce({ id: actor.sub, role: 'OWNER' })
      .mockResolvedValueOnce({ id: other, role: 'OWNER' });
    await expect(service.changeStatus(actor, actor.sub, AccountStatus.SUSPENDED))
      .rejects.toThrow('Cannot suspend your own account');
    await expect(service.changeStatus(actor, other, AccountStatus.SUSPENDED))
      .rejects.toThrow('Cannot change a privileged account');
    expect(update).not.toHaveBeenCalled();
  });

  it('lets admin suspend a USER account', async () => {
    const { service, findUnique, update } = fixture();
    findUnique.mockResolvedValue({ id: other, role: 'USER' });
    update.mockResolvedValue({ id: other, status: 'SUSPENDED' });
    await expect(service.changeStatus({ ...actor, role: 'ADMIN' }, other, AccountStatus.SUSPENDED))
      .resolves.toMatchObject({ status: 'SUSPENDED' });
  });
});
