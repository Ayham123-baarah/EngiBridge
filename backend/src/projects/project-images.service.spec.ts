import { describe, expect, it, vi } from 'vitest';
import type { PrismaService } from '../prisma/prisma.service.js';
import { ProjectImagesService } from './project-images.service.js';
import { storeProjectImage, removeProjectImage, readProjectImage } from './project-image-storage.js';

vi.mock('./project-image-storage.js', () => ({
  MAX_PROJECT_IMAGES: 8, storeProjectImage: vi.fn().mockResolvedValue('new.webp'),
  removeProjectImage: vi.fn().mockResolvedValue(undefined), readProjectImage: vi.fn().mockResolvedValue(Buffer.from('image')),
}));

const id = 'b5e8ef02-5fc7-4b9d-9808-833c9454cb81';
const owner = 'ada0e5be-a10e-4a51-9dc9-f6c1ce12a861';
const imageId = 'b5e8ef02-5fc7-4b9d-9808-833c9454cb82';
const file = { buffer: Buffer.from('fixture') };

function fixture() {
  vi.clearAllMocks();
  const project = {
    findFirst: vi.fn().mockResolvedValue({ revision: 0 }),
    updateMany: vi.fn().mockResolvedValue({ count: 1 }),
  };
  const projectMedia = {
    count: vi.fn().mockResolvedValue(0), findMany: vi.fn().mockResolvedValue([]),
    create: vi.fn().mockResolvedValue({}), findFirst: vi.fn().mockResolvedValue({ id: imageId, isCover: true, storageKey: 'old.webp' }),
    updateMany: vi.fn().mockResolvedValue({ count: 1 }), update: vi.fn().mockResolvedValue({}),
    delete: vi.fn().mockResolvedValue({}),
  };
  const tx = { project, projectMedia };
  const transaction = vi.fn((fn: (client: typeof tx) => unknown) => fn(tx));
  const service = new ProjectImagesService({ ...tx, $transaction: transaction } as unknown as PrismaService);
  return { service, project, projectMedia, transaction };
}

describe('ProjectImagesService', () => {
  it('sets the first image as cover and increments revision', async () => {
    const { service, project, projectMedia } = fixture();
    await expect(service.add(id, owner, 0, file)).resolves.toMatchObject({ revision: 1, status: 'DRAFT' });
    expect(projectMedia.create).toHaveBeenCalledWith({ data: {
      projectId: id, type: 'IMAGE', storageKey: 'new.webp', isCover: true, sortOrder: 0,
    } });
    expect(project.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { id, ownerId: owner, archivedAt: null, revision: 0 },
      data: expect.objectContaining({ status: 'DRAFT', publishedAt: null, revision: { increment: 1 } }),
    }));
  });

  it('appends a photo without replacing the cover', async () => {
    const { service, projectMedia } = fixture();
    projectMedia.findMany.mockResolvedValue([{ id: imageId, isCover: true, sortOrder: 3 }]);
    await service.add(id, owner, 0, file);
    expect(projectMedia.create).toHaveBeenCalledWith({ data: expect.objectContaining({ isCover: false, sortOrder: 4 }) });
  });

  it('rejects non-owners and stale revisions before storage', async () => {
    const { service, project } = fixture();
    await expect(service.add(id, owner, 1, file)).rejects.toThrow('Project changed');
    project.findFirst.mockResolvedValue(null);
    await expect(service.add(id, owner, 0, file)).rejects.toThrow('Project not found');
    expect(storeProjectImage).not.toHaveBeenCalled();
  });

  it('enforces the eight photo limit before storage', async () => {
    const { service, projectMedia } = fixture();
    projectMedia.count.mockResolvedValue(8);
    await expect(service.add(id, owner, 0, file)).rejects.toThrow('up to 8');
    expect(storeProjectImage).not.toHaveBeenCalled();
  });

  it('removes the newly stored file on a concurrent revision conflict', async () => {
    const { service, project, projectMedia } = fixture();
    project.updateMany.mockResolvedValue({ count: 0 });
    await expect(service.add(id, owner, 0, file)).rejects.toThrow('Project changed');
    expect(removeProjectImage).toHaveBeenCalledWith(id, 'new.webp');
    expect(projectMedia.create).not.toHaveBeenCalled();
  });

  it('changes cover only within the owned project', async () => {
    const { service, projectMedia } = fixture();
    await service.cover(id, imageId, owner, 0);
    expect(projectMedia.findFirst).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: imageId, projectId: id, type: 'IMAGE' },
    }));
    expect(projectMedia.updateMany).toHaveBeenCalledWith({
      where: { projectId: id, type: 'IMAGE', isCover: true }, data: { isCover: false },
    });
    expect(projectMedia.update).toHaveBeenCalledWith({ where: { id: imageId }, data: { isCover: true } });
  });

  it('rejects a cover from another project', async () => {
    const { service, projectMedia } = fixture();
    projectMedia.findFirst.mockResolvedValue(null);
    await expect(service.cover(id, imageId, owner, 0)).rejects.toThrow('Project image not found');
    expect(projectMedia.update).not.toHaveBeenCalled();
  });

  it('removes an image and promotes the next cover', async () => {
    const { service, projectMedia } = fixture();
    projectMedia.findFirst.mockResolvedValueOnce({ id: imageId, isCover: true, storageKey: 'old.webp' })
      .mockResolvedValueOnce({ id: 'next' });
    await service.remove(id, imageId, owner, 0);
    expect(projectMedia.delete).toHaveBeenCalledWith({ where: { id: imageId } });
    expect(projectMedia.update).toHaveBeenCalledWith({ where: { id: 'next' }, data: { isCover: true } });
    expect(removeProjectImage).toHaveBeenCalledWith(id, 'old.webp');
  });

  it('does not read private images through public routes', async () => {
    const { service, projectMedia } = fixture();
    projectMedia.findFirst.mockResolvedValue(null);
    await expect(service.image(id, imageId)).rejects.toThrow('Project image not found');
    expect(projectMedia.findFirst).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ project: expect.objectContaining({
        id, status: 'APPROVED', archivedAt: null, publishedAt: { not: null },
      }) }),
    }));
    expect(readProjectImage).not.toHaveBeenCalled();
  });

  it('restricts private access to owners and submitted-project moderators', async () => {
    const { service, projectMedia } = fixture();
    await service.image(id, imageId, { sub: owner, role: 'USER' });
    expect(projectMedia.findFirst).toHaveBeenLastCalledWith(expect.objectContaining({
      where: expect.objectContaining({ project: { id, archivedAt: null, OR: [{ ownerId: owner }] } }),
    }));
    await service.image(id, imageId, { sub: 'admin', role: 'ADMIN' });
    expect(projectMedia.findFirst).toHaveBeenLastCalledWith(expect.objectContaining({
      where: expect.objectContaining({ project: { id, archivedAt: null, OR: [
        { ownerId: 'admin' }, { status: { in: ['PENDING', 'APPROVED', 'REJECTED'] } },
      ] } }),
    }));
  });

  it('returns safe image URLs instead of storage keys', async () => {
    const { service, project } = fixture();
    project.findFirst.mockResolvedValue({ media: [{ id: imageId, isCover: true, sortOrder: 0 }] });
    await expect(service.list(id)).resolves.toEqual({ items: [
      { id: imageId, isCover: true, sortOrder: 0, url: '/projects/' + id + '/images/' + imageId },
    ] });
  });
});
