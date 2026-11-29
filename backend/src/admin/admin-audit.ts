import type { Prisma } from '../generated/prisma/client.js';
import type { PrismaService } from '../prisma/prisma.service.js';

export function audited<T extends { id: string | number } | null>(
  prisma: PrismaService, actor: { sub: string; role: string }, action: string,
  mutate: (tx: Prisma.TransactionClient) => Promise<T>, detail = '',
) {
  return prisma.$transaction(async tx => {
    const result = await mutate(tx);
    if (result === null) throw new Error('Administrative mutation returned no target');
    await tx.adminAuditEvent.create({ data: {
      actorId: actor.sub, actorRole: actor.role, action, targetId: String(result.id), detail,
      targetName: 'title' in result && typeof result.title === 'string' ? result.title :
        'name' in result && typeof result.name === 'string' ? result.name : null,
    } });
    return result;
  });
}
