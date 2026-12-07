import { describe, expect, it, vi } from 'vitest';
import type { PrismaService } from '../prisma/prisma.service.js';
import { ProjectModerationService } from './project-moderation.service.js';

const id = 'b5e8ef02-5fc7-4b9d-9808-833c9454cb81';
const admin = { sub: 'moderator', role: 'ADMIN' };
const user = { sub: 'author', role: 'USER' };
const pending = { id, title: 'CNC prototype', ownerId: user.sub, revision: 2,
  status: 'PENDING', shortDescription: 'CNC', description: 'Hardware prototype' };
const approve = { status: 'APPROVED', revision: 2 } as const;

function fixture() {
  const project = {
    findMany: vi.fn().mockResolvedValue([]), findFirst: vi.fn().mockResolvedValue(pending),
    updateMany: vi.fn().mockResolvedValue({ count: 1 }),
  };
  const audit = { create: vi.fn().mockResolvedValue({}) };
  const tx = { project, adminAuditEvent: audit };
  const transaction = vi.fn((fn: (client: typeof tx) => unknown) => fn(tx));
  const service = new ProjectModerationService({ ...tx, $transaction: transaction } as unknown as PrismaService);
  return { service, project, audit, transaction };
}

describe('ProjectModerationService', () => {
  it('rejects all moderation operations from regular users', async () => {
    const { service, project, transaction } = fixture();
    await expect(service.list(user, {})).rejects.toThrow('Insufficient permissions');
    await expect(service.detail(user, id)).rejects.toThrow('Insufficient permissions');
    await expect(service.review(user, id, approve)).rejects.toThrow('Insufficient permissions');
    await expect(service.archive(user, id, { revision: 2, reason: 'Violation' })).rejects.toThrow('Insufficient permissions');
    expect(transaction).not.toHaveBeenCalled();
    expect(project.findMany).not.toHaveBeenCalled();
  });

  it('lists pending projects by default and excludes archived projects', async () => {
    const { service, project } = fixture();
    await service.list(admin, { page: 2, limit: 5 });
    expect(project.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { archivedAt: null, status: 'PENDING' }, skip: 5, take: 6,
    }));
  });

  it('does not expose private drafts to moderators', async () => {
    const { service, project } = fixture();
    project.findFirst.mockResolvedValue(null);
    await expect(service.detail(admin, id)).rejects.toThrow('Project not found');
    expect(project.findFirst).toHaveBeenCalledWith(expect.objectContaining({
      where: { id, archivedAt: null, status: { in: ['PENDING', 'APPROVED', 'REJECTED'] } },
    }));
  });

  it('prevents a moderator from reviewing their own project', async () => {
    const { service, project, audit } = fixture();
    await expect(service.review({ sub: user.sub, role: 'OWNER' }, id, approve)).rejects.toThrow('cannot review your own project');
    expect(project.updateMany).not.toHaveBeenCalled();
    expect(audit.create).not.toHaveBeenCalled();
  });

  it('approves a complete current revision and records the decision in the transaction', async () => {
    const { service, project, audit, transaction } = fixture();
    await expect(service.review(admin, id, approve)).resolves.toMatchObject({ status: 'APPROVED', revision: 3 });
    expect(transaction).toHaveBeenCalledTimes(1);
    expect(project.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({
        id, status: 'PENDING', revision: 2, archivedAt: null,
        category: { active: true }, media: { some: { type: 'IMAGE', isCover: true } },
        components: { some: {} }, owner: { status: 'ACTIVE', emailVerifiedAt: { not: null } },
      }),
      data: expect.objectContaining({ publishedAt: expect.any(Date), rejectionReason: null, status: 'APPROVED' }),
    }));
    expect(audit.create).toHaveBeenCalledWith({ data: expect.objectContaining({
      action: 'project.approved', actorId: admin.sub, targetId: id, targetName: pending.title,
    }) });
  });

  it('requires a meaningful rejection reason', async () => {
    const { service, transaction } = fixture();
    await expect(service.review(admin, id, { status: 'REJECTED', revision: 2, rejectionReason: '  ' })).rejects.toThrow('rejection reason is required');
    expect(transaction).not.toHaveBeenCalled();
  });

  it('rejects with a trimmed reason and no publication date', async () => {
    const { service, project, audit } = fixture();
    await service.review(admin, id, { status: 'REJECTED', revision: 2, rejectionReason: ' Not a hardware project ' });
    expect(project.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ status: 'REJECTED', publishedAt: null, rejectionReason: 'Not a hardware project' }),
    }));
    expect(audit.create).toHaveBeenCalledWith({ data: expect.objectContaining({ action: 'project.rejected', detail: 'Not a hardware project' }) });
  });

  it('blocks stale and already reviewed revisions', async () => {
    const { service, project, audit } = fixture();
    await expect(service.review(admin, id, { ...approve, revision: 1 })).rejects.toThrow('Project changed');
    project.findFirst.mockResolvedValue({ ...pending, status: 'APPROVED' });
    await expect(service.review(admin, id, approve)).rejects.toThrow('Project changed');
    expect(project.updateMany).not.toHaveBeenCalled();
    expect(audit.create).not.toHaveBeenCalled();
  });

  it('does not record a successful review when the atomic update fails', async () => {
    const { service, project, audit } = fixture();
    project.updateMany.mockResolvedValue({ count: 0 });
    await expect(service.review(admin, id, approve)).rejects.toThrow('no longer meets publication requirements');
    expect(audit.create).not.toHaveBeenCalled();
  });

  it('archives violating submitted content without deleting data and records the reason', async () => {
    const { service, project, audit } = fixture();
    await service.archive(admin, id, { revision: 2, reason: 'Violating content' });
    expect(project.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      data: expect.objectContaining({ archivedAt: expect.any(Date), publishedAt: null, revision: { increment: 1 } }),
    }));
    expect(audit.create).toHaveBeenCalledWith({ data: expect.objectContaining({ action: 'project.archived', detail: 'Violating content' }) });
  });
});
