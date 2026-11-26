import { describe, expect, it, vi } from 'vitest';
import { PrismaService } from '../prisma/prisma.service.js';
import { CatalogService } from './catalog.service.js';

function fixture() {
  const findMany = vi.fn();
  const findUnique = vi.fn();
  const create = vi.fn();
  const update = vi.fn();
  const remove = vi.fn();
  const prisma = {
    catalogCategory: { findMany, findUnique, create },
    catalogSubcategory: { findMany, findUnique, create },
    catalogComponent: { findMany, findUnique, create, update, delete: remove },
  } as unknown as PrismaService;
  return { service: new CatalogService(prisma), findMany, findUnique, create, update, remove };
}

describe('CatalogService', () => {
  it('allows public catalog reads', async () => {
    const { service, findMany } = fixture();
    findMany.mockResolvedValue([]);
    await expect(service.components()).resolves.toEqual([]);
  });
  it('blocks ordinary users from editing catalog', () => {
    const { service } = fixture();
    expect(() => service.requireEditor('USER')).toThrow('requires ADMIN or OWNER');
    expect(() => service.requireEditor('ADMIN')).not.toThrow();
    expect(() => service.requireEditor('OWNER')).not.toThrow();
  });
  it('rejects subcategory not belonging to selected category', async () => {
    const { service, findUnique, create } = fixture();
    findUnique.mockResolvedValue({ id: 2, categoryId: 9 });
    await expect(service.createComponent({
      id: 'catalog-1', name: 'Part', categoryId: 3, subcategoryId: 2,
    })).rejects.toThrow('Subcategory must belong to selected category');
    expect(create).not.toHaveBeenCalled();
  });
  it('deletes only an existing component', async () => {
    const { service, findUnique, remove } = fixture();
    findUnique.mockResolvedValue({ id: 'catalog-1' });
    remove.mockResolvedValue({ id: 'catalog-1' });
    await expect(service.removeComponent('catalog-1')).resolves.toEqual({ id: 'catalog-1' });
    expect(remove).toHaveBeenCalledWith({ where: { id: 'catalog-1' } });
  });
});
