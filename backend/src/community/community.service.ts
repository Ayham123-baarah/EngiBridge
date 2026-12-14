import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import type { Prisma } from '../generated/prisma/client.js';
import { PrismaService } from '../prisma/prisma.service.js';
import type { CommunityPostDto, CommunityFeedQuery, CommunityCommentDto, CommunityReactionDto, CommunityFollowDto, CommunityAnswerDto } from './community.dto.js';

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
      author: { ...active, ...(query.scope === 'following' ? { communityFollowers: { some: { followerId: actor } } } : {}) },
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
      include: { author: { select: { ...authorSelect, communityFollowers: { where: { followerId: actor }, select: { followerId: true } } } }, reactions: { where: { userId: actor }, select: { type: true } },
        _count: { select: { comments: { where: { author: active } },
          reactions: { where: { type: { not: 'SAVE' }, user: active } } } } },
    });
    return { items: rows.slice(0, limit).map(({ author, reactions, _count, ...post }) => ({
      ...post, author: presentAuthor({ id: author.id, name: author.name, username: author.username, major: author.major, photos: author.photos }),
      followingAuthor: author.communityFollowers.length > 0, myReactions: reactions.map(r => r.type),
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
      data: { body, type: dto.type, tags: communityTags(body), ...(dto.type !== 'QUESTION' ? { acceptedCommentId: null } : {}) } });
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
    const post = await this.prisma.communityPost.findFirst({ where: { id, author: active }, select: { acceptedCommentId: true } });
    if (!post) throw new NotFoundException('Post not found');
    const rows = await this.prisma.communityComment.findMany({ where: { postId: id, author: active },
      orderBy: [{ createdAt: 'asc' }, { id: 'asc' }], skip: (page - 1) * limit, take: limit + 1,
      include: { author: { select: authorSelect }, parent: { select: { author: { select: { username: true, status: true, emailVerifiedAt: true } } } } } });
    return { items: rows.slice(0, limit).map(({ author, parent, ...comment }) => ({ ...comment, author: presentAuthor(author),
      parentUsername: parent?.author.status === 'ACTIVE' && parent.author.emailVerifiedAt ? parent.author.username : null,
      accepted: comment.id === post.acceptedCommentId })), hasMore: rows.length > limit };
  }

  async comment(actor: string, id: string, dto: CommunityCommentDto) {
    await this.requirePost(id);
    const body = communityBody(dto.body, 2000);
    if (dto.parentId && !await this.prisma.communityComment.findFirst({ where: { id: dto.parentId, postId: id, author: active }, select: { id: true } })) {
      throw new NotFoundException('Comment not found');
    }
    return this.prisma.communityComment.create({ data: { postId: id, authorId: actor, body, parentId: dto.parentId }, select: { id: true } });
  }

  async deleteComment(actor: string, id: string) {
    const result = await this.prisma.communityComment.deleteMany({ where: { id, authorId: actor } });
    if (!result.count) throw new NotFoundException('Comment not found');
    return { deleted: true };
  }

  async follow(actor: string, id: string, dto: CommunityFollowDto) {
    if (actor === id) throw new BadRequestException('Cannot follow yourself');
    const key = { followerId: actor, followedId: id };
    if (!dto.active) {
      await this.prisma.communityFollow.deleteMany({ where: key });
      return { active: false };
    }
    if (!await this.prisma.user.findFirst({ where: { id, ...active }, select: { id: true } }))
      throw new NotFoundException('Member not found');
    await this.prisma.communityFollow.upsert({ where: { followerId_followedId: key }, create: key, update: {} });
    return { active: true };
  }

  async answer(actor: string, id: string, dto: CommunityAnswerDto) {
    const post = await this.prisma.communityPost.findFirst({ where: { id, authorId: actor, type: 'QUESTION' }, select: { id: true } });
    if (!post) throw new NotFoundException('Question not found');
    if (dto.active && !await this.prisma.communityComment.findFirst({ where: { id: dto.commentId, postId: id, parentId: null, author: active }, select: { id: true } }))
      throw new NotFoundException('Answer not found');
    const result = await this.prisma.communityPost.updateMany({
      where: { id, authorId: actor, type: 'QUESTION', ...(dto.active ? {} : { acceptedCommentId: dto.commentId }) },
      data: { acceptedCommentId: dto.active ? dto.commentId : null },
    });
    return { updated: result.count === 1 };
  }

  async discover(actor: string) {
    const viewer = await this.prisma.user.findUnique({ where: { id: actor }, select: { major: true, university: true, skills: true } });
    const [posts, candidates] = await Promise.all([
      this.prisma.communityPost.findMany({ where: { author: active, createdAt: { gte: new Date(Date.now() - 7 * 86400000) } },
        orderBy: [{ createdAt: 'desc' }, { id: 'desc' }], take: 500, select: { tags: true } }),
      this.prisma.user.findMany({ where: { ...active, id: { not: actor }, communityFollowers: { none: { followerId: actor } } },
        orderBy: [{ createdAt: 'desc' }, { id: 'desc' }], take: 100,
        select: { ...authorSelect, university: true, skills: true } }),
    ]);
    const counts = new Map<string, number>();
    for (const post of posts) for (const tag of post.tags) counts.set(tag, (counts.get(tag) ?? 0) + 1);
    const score = (u: typeof candidates[number]) => (viewer?.major && viewer.major.toLowerCase() === u.major.toLowerCase() ? 3 : 0)
      + (viewer?.university && viewer.university.toLowerCase() === u.university.toLowerCase() ? 2 : 0)
      + u.skills.filter(skill => viewer?.skills.some(s => s.toLowerCase() === skill.toLowerCase())).length;
    return { topics: [...counts.entries()].sort((a,b) => b[1] - a[1] || a[0].localeCompare(b[0])).slice(0,8).map(([tag,count]) => ({ tag,count })),
      people: candidates.sort((a,b) => score(b) - score(a)).slice(0,5).map(({ university: _university, skills: _skills, ...author }) => presentAuthor(author)) };
  }
}
