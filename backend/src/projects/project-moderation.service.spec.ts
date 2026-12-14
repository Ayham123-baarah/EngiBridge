import { describe, expect, it, vi } from 'vitest';
import type { PrismaService } from '../prisma/prisma.service.js';
import { reportHiddenProjectReason } from './project-moderation-policy.js';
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
  const audit = { create: vi.fn().mockResolvedValue({}), findFirst: vi.fn().mockResolvedValue({id:'event'}) };
  const tx = { project, adminAuditEvent: audit };
  const transaction = vi.fn((fn: (client: typeof tx) => unknown) => fn(tx));
  const service = new ProjectModerationService({ ...tx, $transaction: transaction } as unknown as PrismaService);
  return { service, project, audit, transaction };
}

describe('ProjectModerationService', () => {
  const owner = {sub:'platform-owner',role:'OWNER'};
  const hidden = {...pending,status:'REJECTED',rejectionReason:reportHiddenProjectReason};
  const restoreBody = {revision:2,reason:'  Accidental test report  '};

  it('allows only the platform owner to restore a report-hidden project and audits the reason', async () => {
    const {service,project,audit,transaction} = fixture();
    project.findFirst.mockResolvedValue(hidden);
    await expect(service.restore(admin,id,restoreBody)).rejects.toThrow('Only the platform owner');
    await expect(service.restore(user,id,restoreBody)).rejects.toThrow('Only the platform owner');
    expect(transaction).not.toHaveBeenCalled();
    await expect(service.restore(owner,id,restoreBody)).resolves.toMatchObject({id,status:'APPROVED',revision:3});
    expect(audit.findFirst).toHaveBeenCalledWith({where:{action:'project.report.hidden',targetId:id},select:{id:true}});
    expect(project.updateMany).toHaveBeenCalledWith({
      where:{id,archivedAt:null,status:'REJECTED',revision:2,rejectionReason:reportHiddenProjectReason,
        category:{active:true},owner:{status:'ACTIVE',emailVerifiedAt:{not:null}},
        media:{some:{type:'IMAGE',isCover:true}},components:{some:{}}},
      data:{status:'APPROVED',rejectionReason:null,publishedAt:expect.any(Date),revision:{increment:1}},
    });
    expect(audit.create).toHaveBeenCalledWith({data:expect.objectContaining({
      action:'project.restored',actorId:owner.sub,targetId:id,detail:'Accidental test report',
    })});
  });

  it('rejects stale revisions, ordinary rejections, self-restoration and missing report history', async () => {
    const {service,project,audit} = fixture();
    project.findFirst.mockResolvedValue(hidden);
    await expect(service.restore(owner,id,{...restoreBody,revision:1})).rejects.toThrow('current report-hidden');
    await expect(service.restore(owner,id,{...restoreBody,reason:'  '})).rejects.toThrow('restoration reason');
    project.findFirst.mockResolvedValueOnce({...hidden,rejectionReason:'Incomplete documentation'});
    await expect(service.restore(owner,id,restoreBody)).rejects.toThrow('current report-hidden');
    project.findFirst.mockResolvedValueOnce({...hidden,ownerId:owner.sub});
    await expect(service.restore(owner,id,restoreBody)).rejects.toThrow('cannot restore your own');
    audit.findFirst.mockResolvedValueOnce(null);
    await expect(service.restore(owner,id,restoreBody)).rejects.toThrow('No recorded report-hide decision');
    expect(project.updateMany).not.toHaveBeenCalled();
    expect(audit.create).not.toHaveBeenCalled();
  });

  it('does not restore or audit a project that fails current publication requirements', async () => {
    const {service,project,audit} = fixture();
    project.findFirst.mockResolvedValue(hidden);
    project.updateMany.mockResolvedValue({count:0});
    await expect(service.restore(owner,id,restoreBody)).rejects.toThrow('no longer meets publication requirements');
    expect(audit.create).not.toHaveBeenCalled();
  });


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
