import { describe, expect, it, vi } from 'vitest';
import type { PrismaService } from '../prisma/prisma.service.js';
import { ProjectResourcesService } from './project-resources.service.js';
import { storeProjectFile, removeProjectFile, openProjectFile } from './project-resource-storage.js';

vi.mock('./project-resource-storage.js', () => ({
  storeProjectFile: vi.fn().mockResolvedValue('file.pdf'),
  removeProjectFile: vi.fn().mockResolvedValue(undefined),
  openProjectFile: vi.fn().mockResolvedValue({ size: 1 }),
}));
const id = 'project', owner = 'author', resource = 'resource';
const pdf = { revision: 0, type: 'PDF', title: ' Report ' } as const;
function fixture() {
  vi.clearAllMocks();
  const project = { findFirst: vi.fn().mockResolvedValue({ revision: 0 }), updateMany: vi.fn().mockResolvedValue({ count: 1 }) };
  const projectMedia = { count: vi.fn().mockResolvedValue(0), create: vi.fn().mockResolvedValue({ id: 'video', type: 'YOUTUBE', externalUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ', sortOrder: 0 }), findFirst: vi.fn(), delete: vi.fn() };
  const projectResource = { count: vi.fn().mockResolvedValue(0), create: vi.fn().mockResolvedValue({ id: resource, title: 'Report', type: 'PDF', externalUrl: null }), findFirst: vi.fn().mockResolvedValue({ storageKey: 'file.pdf' }), delete: vi.fn() };
  const tx = { project, projectMedia, projectResource };
  const service = new ProjectResourcesService({ ...tx, $transaction: vi.fn((fn: (client: typeof tx) => unknown) => fn(tx)) } as unknown as PrismaService);
  return { service, ...tx };
}

describe('ProjectResourcesService', () => {
  it('adds a canonical YouTube link and resets approval', async () => {
    const { service, project, projectMedia } = fixture();
    await expect(service.addYouTube(id, owner, 0, 'https://youtu.be/dQw4w9WgXcQ')).resolves.toMatchObject({ revision: 1, status: 'DRAFT' });
    expect(project.updateMany).toHaveBeenCalledWith(expect.objectContaining({ where: { id, ownerId: owner, archivedAt: null, revision: 0 }, data: expect.objectContaining({ publishedAt: null, revision: { increment: 1 } }) }));
    expect(projectMedia.create).toHaveBeenCalledWith(expect.objectContaining({ data: expect.objectContaining({ type: 'YOUTUBE', externalUrl: 'https://www.youtube.com/watch?v=dQw4w9WgXcQ' }) }));
  });
  it('adds safe external resources without downloading remote files', async () => {
    const { service, projectResource } = fixture();
    await service.addLink(id, owner, { ...pdf, type: 'SOURCE_CODE', url: 'https://github.com/example/project' });
    expect(projectResource.create).toHaveBeenCalledWith(expect.objectContaining({ data: { projectId: id, title: 'Report', type: 'SOURCE_CODE', externalUrl: 'https://github.com/example/project' } }));
    expect(storeProjectFile).not.toHaveBeenCalled();
  });
  it('blocks non-owners and stale revisions before uploading', async () => {
    const { service, project } = fixture();
    await expect(service.addPdf(id, owner, { ...pdf, revision: 1 }, Buffer.alloc(1))).rejects.toThrow('Project changed');
    project.findFirst.mockResolvedValue(null);
    await expect(service.addVideo(id, owner, 0, Buffer.alloc(1))).rejects.toThrow('Project not found');
    expect(storeProjectFile).not.toHaveBeenCalled();
  });
  it('enforces resource and video limits before storage', async () => {
    const { service, projectResource, projectMedia } = fixture();
    projectResource.count.mockResolvedValue(10);
    projectMedia.count.mockResolvedValue(2);
    await expect(service.addPdf(id, owner, pdf, Buffer.alloc(1))).rejects.toThrow('up to 10');
    await expect(service.addVideo(id, owner, 0, Buffer.alloc(1))).rejects.toThrow('up to 2');
    expect(storeProjectFile).not.toHaveBeenCalled();
  });
  it('cleans new files after a conflicting revision', async () => {
    const { service, project } = fixture();
    project.updateMany.mockResolvedValue({ count: 0 });
    await expect(service.addPdf(id, owner, pdf, Buffer.alloc(1))).rejects.toThrow('Project changed');
    expect(removeProjectFile).toHaveBeenCalledWith(id, 'file.pdf');
  });
  it('returns resource URLs without exposing storage keys', async () => {
    const { service, projectResource } = fixture();
    await expect(service.addPdf(id, owner, pdf, Buffer.alloc(1))).resolves.toMatchObject({ item: { url: '/projects/project/private-resources/resource' } });
    expect(projectResource.create).toHaveBeenCalledWith(expect.objectContaining({ data: expect.objectContaining({ storageKey: 'file.pdf', title: 'Report' }) }));
  });
  it('does not serve unpublished files to public readers', async () => {
    const { service, projectResource } = fixture();
    projectResource.findFirst.mockResolvedValue(null);
    await expect(service.file(id, resource, 'resources')).rejects.toThrow('Project file not found');
    expect(projectResource.findFirst).toHaveBeenCalledWith(expect.objectContaining({ where: expect.objectContaining({ project: expect.objectContaining({ status: 'APPROVED', archivedAt: null, publishedAt: { not: null } }) }) }));
    expect(openProjectFile).not.toHaveBeenCalled();
  });
  it('scopes private files to project owners and moderators of submitted projects', async () => {
    const { service, projectResource } = fixture();
    await service.file(id, resource, 'resources', { sub: owner, role: 'USER' });
    expect(projectResource.findFirst).toHaveBeenCalledWith(expect.objectContaining({ where: expect.objectContaining({ project: { id, archivedAt: null, OR: [{ ownerId: owner }] } }) }));
    await service.file(id, resource, 'resources', { sub: 'admin', role: 'ADMIN' });
    expect(projectResource.findFirst).toHaveBeenLastCalledWith(expect.objectContaining({ where: expect.objectContaining({ project: { id, archivedAt: null, OR: [{ ownerId: 'admin' }, { status: { in: ['PENDING', 'APPROVED', 'REJECTED'] } }] } }) }));
  });
  it('removes owned resources and cleans files after the transaction', async () => {
    const { service, projectResource } = fixture();
    await service.remove(id, resource, owner, 0, 'resources');
    expect(projectResource.findFirst).toHaveBeenCalledWith(expect.objectContaining({ where: { id: resource, projectId: id } }));
    expect(projectResource.delete).toHaveBeenCalledWith({ where: { id: resource } });
    expect(removeProjectFile).toHaveBeenCalledWith(id, 'file.pdf');
  });
});
