import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import type { Prisma } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import type { CommunityPostDto, CommunityFeedQuery, CommunityCommentDto, CommunityReactionDto } from './community.dto.js';

const active = { status: 'ACTIVE', emailVerifiedAt: { not: null } } as const;
const authorSelect = { id: true, name: true, username: true, major: true,
  photos: { where: { kind: 'AVATAR' as const }, select: { version: true }, take: 1 } } as const;
type Author = Prisma.UserGetPayload<{ select: typeof authorSelect }>;
function presentAuthor({ photos, ...author }: Author) {
  return { ...author, avatarUrl: photos[0] ? '/profiles/' + author.id + '/photos/avatar/' + photos[0].version : null };
}
export function communityBody(raw: string, max: number) {
  const body = raw.trim();
  if (!body || body.length > max) throw new BadRequestException('Invalid content length');
  return body;
}
export function communityTags(body: string) {
  return [...new Set(Array.from(body.matchAll(/#([\p{L}\p{N}_]{1,40})/gu), m => m[1].toLowerCase()))].slice(0, 12);
}
const limit = 20;
@Injectable()
export class CommunityService {
  constructor(private readonly prisma: PrismaService) {}

  async feed(actor: string, query: CommunityFeedQuery) {
    const q = query.q?.trim() ?? '';
    const literal = q.replace(/[\\%_]/g, '\\$&');
    const page = query.page ?? 1;
    const where: Prisma.CommunityPostWhereInput = {
      author: active,
      ...(query.type ? { type: query.type } : {}),
      ...(query.scope === 'mine' ? { authorId: actor } : {}),
      ...(query.scope === 'saved' ? { reactions: { some: { userId: actor, type: 'SAVE' } } } : {}),
      ...(q.startsWith('#') ? { tags: { has: q.slice(1).toLowerCase() } } :
        q ? { OR: [{ body: { contains: literal, mode: 'insensitive' } },
          { author: { name: { contains: literal, mode: 'insensitive' } } },
          { author: { username: { contains: literal, mode: 'insensitive' } } }] } : {}),
    };
    const rows = await this.prisma.communityPost.findMany({
      where, orderBy: [{ createdAt: 'desc' }, { id: 'desc' }], skip: (page - 1) * limit, take: limit + 1,
      include: { author: { select: authorSelect }, reactions: { where: { userId: actor }, select: { type: true } },
        _count: { select: { comments: { where: { author: active } },
          reactions: { where: { type: { not: 'SAVE' }, user: active } } } } },
    });
    return { items: rows.slice(0, limit).map(({ author, reactions, _count, ...post }) => ({
      ...post, author: presentAuthor(author), myReactions: reactions.map(r => r.type),
      commentCount: _count.comments, reactionCount: _count.reactions,
    })), hasMore: rows.length > limit };
  }

  async create(actor: string, dto: CommunityPostDto) {
    const body = communityBody(dto.body, 4000);
    return this.prisma.communityPost.create({ data: { authorId: actor, type: dto.type, body, tags: communityTags(body) }, select: { id: true } });
  }

  async edit(actor: string, id: string, dto: CommunityPostDto) {
    const body = communityBody(dto.body, 4000);
    const result = await this.prisma.communityPost.updateMany({ where: { id, authorId: actor },
      data: { body, type: dto.type, tags: communityTags(body) } });
    if (!result.count) throw new NotFoundException('Post not found');
    return { updated: true };
  }

  async remove(actor: string, id: string) {
    const result = await this.prisma.communityPost.deleteMany({ where: { id, authorId: actor } });
    if (!result.count) throw new NotFoundException('Post not found');
    return { deleted: true };
  }

  private async requirePost(id: string) {
    if (!await this.prisma.communityPost.findFirst({ where: { id, author: active }, select: { id: true } }))
      throw new NotFoundException('Post not found');
  }

  async react(actor: string, id: string, dto: CommunityReactionDto) {
    await this.requirePost(id);
    const key = { postId: id, userId: actor, type: dto.type };
    if (dto.active) await this.prisma.communityReaction.upsert({ where: { postId_userId_type: key }, create: key, update: {} });
    else await this.prisma.communityReaction.deleteMany({ where: key });
    return { active: dto.active };
  }

  async comments(id: string, page = 1) {
    await this.requirePost(id);
    const rows = await this.prisma.communityComment.findMany({ where: { postId: id, author: active },
      orderBy: [{ createdAt: 'asc' }, { id: 'asc' }], skip: (page - 1) * limit, take: limit + 1,
      include: { author: { select: authorSelect } } });
    return { items: rows.slice(0, limit).map(({ author, ...comment }) => ({ ...comment, author: presentAuthor(author) })), hasMore: rows.length > limit };
  }

  async comment(actor: string, id: string, dto: CommunityCommentDto) {
    await this.requirePost(id);
    const body = communityBody(dto.body, 2000);
    return this.prisma.communityComment.create({ data: { postId: id, authorId: actor, body }, select: { id: true } });
  }

  async deleteComment(actor: string, id: string) {
    const result = await this.prisma.communityComment.deleteMany({ where: { id, authorId: actor } });
    if (!result.count) throw new NotFoundException('Comment not found');
    return { deleted: true };
  }
}
