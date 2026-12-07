import { describe, expect, it, vi } from 'vitest';
import type { PrismaService } from '../prisma/prisma.service.js';
import { ProjectComponentsService } from './project-components.service.js';

const id = 'b5e8ef02-5fc7-4b9d-9808-833c9454cb81';
const ownerId = 'ada0e5be-a10e-4a51-9dc9-f6c1ce12a861';
const listingId = 'b5e8ef02-5fc7-4b9d-9808-833c9454cb82';
const body = { revision: 2, components: [
  { catalogComponentId: 'arduino', quantity: 2 },
  { marketplaceListingId: listingId, quantity: 1 },
  { componentName: ' Custom frame ', quantity: 1, notes: ' Steel ' },
] };

function fixture() {
  const project = {
    findFirst: vi.fn().mockResolvedValue({ revision: 2 }),
    updateMany: vi.fn().mockResolvedValue({ count: 1 }),
  };
  const catalogComponent = { findMany: vi.fn().mockResolvedValue([{ id: 'arduino', name: 'Arduino Uno' }]) };
  const marketplaceListing = { findMany: vi.fn().mockResolvedValue([{ id: listingId, title: 'Stepper motor' }]) };
  const projectComponent = {
    deleteMany: vi.fn().mockResolvedValue({ count: 0 }),
    createMany: vi.fn().mockResolvedValue({ count: 3 }),
    findMany: vi.fn().mockResolvedValue([]),
  };
  const tx = { project, catalogComponent, marketplaceListing, projectComponent };
  const transaction = vi.fn((fn: (client: typeof tx) => unknown) => fn(tx));
  const service = new ProjectComponentsService({ ...tx, $transaction: transaction } as unknown as PrismaService);
  return { service, transaction, ...tx };
}

describe('ProjectComponentsService', () => {
  it('replaces ordered custom and linked parts in one transaction with canonical names', async () => {
    const { service, project, projectComponent, transaction, marketplaceListing } = fixture();
    await expect(service.replace(id, ownerId, body)).resolves.toMatchObject({ id, revision: 3, status: 'DRAFT' });
    expect(transaction).toHaveBeenCalledTimes(1);
    expect(project.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { id, ownerId, archivedAt: null, revision: 2 },
      data: expect.objectContaining({ status: 'DRAFT', publishedAt: null, revision: { increment: 1 } }),
    }));
    expect(marketplaceListing.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: { in: [listingId] }, status: 'APPROVED', availability: 'AVAILABLE', seller: { status: 'ACTIVE' } },
    }));
    expect(projectComponent.deleteMany).toHaveBeenCalledWith({ where: { projectId: id } });
    expect(projectComponent.createMany).toHaveBeenCalledWith({ data: [
      { projectId: id, componentName: 'Arduino Uno', quantity: 2, notes: '', sortOrder: 0, catalogComponentId: 'arduino', marketplaceListingId: null },
      { projectId: id, componentName: 'Stepper motor', quantity: 1, notes: '', sortOrder: 1, catalogComponentId: null, marketplaceListingId: listingId },
      { projectId: id, componentName: 'Custom frame', quantity: 1, notes: 'Steel', sortOrder: 2, catalogComponentId: null, marketplaceListingId: null },
    ] });
  });

  it('blocks non-owner edits before changing data', async () => {
    const { service, project, projectComponent } = fixture();
    project.findFirst.mockResolvedValue(null);
    await expect(service.replace(id, ownerId, body)).rejects.toThrow('Project not found');
    expect(project.updateMany).not.toHaveBeenCalled();
    expect(projectComponent.deleteMany).not.toHaveBeenCalled();
  });

  it('blocks stale revisions and concurrent changes', async () => {
    const { service, project, projectComponent } = fixture();
    await expect(service.replace(id, ownerId, { ...body, revision: 1 })).rejects.toThrow('Project changed');
    project.updateMany.mockResolvedValue({ count: 0 });
    await expect(service.replace(id, ownerId, body)).rejects.toThrow('Project changed');
    expect(projectComponent.deleteMany).not.toHaveBeenCalled();
  });

  it('rejects missing catalog entries before replacing the list', async () => {
    const { service, catalogComponent, projectComponent } = fixture();
    catalogComponent.findMany.mockResolvedValue([]);
    await expect(service.replace(id, ownerId, body)).rejects.toThrow('Catalog component not found');
    expect(projectComponent.deleteMany).not.toHaveBeenCalled();
  });

  it('rejects unavailable marketplace listings', async () => {
    const { service, marketplaceListing, projectComponent } = fixture();
    marketplaceListing.findMany.mockResolvedValue([]);
    await expect(service.replace(id, ownerId, body)).rejects.toThrow('Marketplace listing is unavailable');
    expect(projectComponent.deleteMany).not.toHaveBeenCalled();
  });

  it('rejects ambiguous linked sources and empty custom names', async () => {
    const { service, projectComponent } = fixture();
    await expect(service.replace(id, ownerId, { revision: 2, components: [
      { catalogComponentId: 'arduino', marketplaceListingId: listingId, quantity: 1 },
    ] })).rejects.toThrow('Choose one component source');
    await expect(service.replace(id, ownerId, { revision: 2, components: [{ quantity: 1 }] }))
      .rejects.toThrow('Component name');
    expect(projectComponent.deleteMany).not.toHaveBeenCalled();
  });

  it('allows clearing a draft list without inserting rows', async () => {
    const { service, projectComponent } = fixture();
    await service.replace(id, ownerId, { revision: 2, components: [] });
    expect(projectComponent.deleteMany).toHaveBeenCalledOnce();
    expect(projectComponent.createMany).not.toHaveBeenCalled();
  });

  it('does not expose components of unpublished projects to the public', async () => {
    const { service, project } = fixture();
    project.findFirst.mockResolvedValue(null);
    await expect(service.publicComponents(id)).rejects.toThrow('Project not found');
    expect(project.findFirst).toHaveBeenCalledWith(expect.objectContaining({
      where: { id, status: 'APPROVED', archivedAt: null, publishedAt: { not: null },
        owner: { status: 'ACTIVE', emailVerifiedAt: { not: null } } },
    }));
  });

  it('restricts private component reads to the owner', async () => {
    const { service, project } = fixture();
    project.findFirst.mockResolvedValue(null);
    await expect(service.mine(id, ownerId)).rejects.toThrow('Project not found');
    expect(project.findFirst).toHaveBeenCalledWith(expect.objectContaining({
      where: { id, ownerId, archivedAt: null },
    }));
  });

  it('keeps the saved name but hides unavailable marketplace links', async () => {
    const { service, project } = fixture();
    project.findFirst.mockResolvedValue({ components: [
      { id: 'a', componentName: 'Motor', quantity: 1, notes: '', sortOrder: 0, catalogComponent: null,
        marketplaceListing: { id: listingId, status: 'APPROVED', availability: 'SOLD', seller: { status: 'ACTIVE' } } },
      { id: 'b', componentName: 'Arduino', quantity: 2, notes: '', sortOrder: 1, catalogComponent: { id: 'arduino' }, marketplaceListing: null },
    ] });
    const result = await service.publicComponents(id);
    expect(result.items).toEqual([
      { id: 'a', componentName: 'Motor', quantity: 1, notes: '', sortOrder: 0, catalogComponentId: null, marketplaceListingId: null },
      { id: 'b', componentName: 'Arduino', quantity: 2, notes: '', sortOrder: 1, catalogComponentId: 'arduino', marketplaceListingId: null },
    ]);
  });
});
