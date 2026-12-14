import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { prepareCommunityFile, COMMUNITY_FILE_COUNT, type CommunityUpload } from './community-media.js';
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
const attachmentSelect = { id: true, filename: true, mime: true, size: true } as const;
const publicProject = { status: 'APPROVED', archivedAt: null, owner: active, category: { active: true } } as const;
const publicListing = { status: 'APPROVED', availability: 'AVAILABLE', seller: active } as const;
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
@Injectable()
export class CommunityService {
  constructor(private readonly prisma: PrismaService) {}

  async feed(actor: string, query: CommunityFeedQuery) {
    const q = query.q?.trim() ?? '';
    const literal = q.replace(/[\\%_]/g, '\\$&');
    const page = query.page ?? 1;
    const where: Prisma.CommunityPostWhereInput = {
      AND: [{ OR: [{ repostOfId: null }, { repostOf: { author: active } }] }],
      ...(query.authorId ? { authorId: query.authorId } : {}),
      ...(query.postId ? { id: query.postId } : {}),
      author: { ...active, ...(query.scope === 'following' ? { communityFollowers: { some: { followerId: actor } } } : {}) },
      ...(query.type ? { type: query.type } : {}),
      ...(query.scope === 'mine' ? { authorId: actor } : {}),
      ...(query.scope === 'saved' ? { reactions: { some: { userId: actor, type: 'SAVE' } } } : {}),
      ...(q.startsWith('#') ? { tags: { has: q.slice(1).toLowerCase() } } :
        q ? { OR: [{ body: { contains: literal, mode: 'insensitive' } },
          { author: { name: { contains: literal, mode: 'insensitive' } } },
          { author: { username: { contains: literal, mode: 'insensitive' } } }] } : {}),
    };
    const personalized = query.scope === 'forYou';
    const rows = await this.prisma.communityPost.findMany({
      where, orderBy: [{ createdAt: 'desc' }, { id: 'desc' }], skip: personalized ? 0 : (page - 1) * limit, take: personalized ? 200 : limit + 1,
      include: { repostOf: { select: { id:true, body:true, author: { select:authorSelect }, _count:{select:{attachments:true}} } }, attachments: { select: attachmentSelect, orderBy: [{ createdAt: 'asc' }, { id: 'asc' }] }, author: { select: { ...authorSelect, communityFollowers: { where: { followerId: actor }, select: { followerId: true } } } }, reactions: { where: { userId: actor }, select: { type: true } },
        _count: { select: { comments: { where: { author: active } },
          reactions: { where: { type: { not: 'SAVE' }, user: active } } } } },
    });
    if (personalized) {
      const viewer = await this.prisma.user.findUnique({ where:{id:actor}, select:{skills:true,major:true} });
      const interests = new Set((viewer?.skills ?? []).flatMap(s => s.toLowerCase().split(/[^\p{L}\p{N}_]+/u)).filter(Boolean));
      const history = await this.prisma.communityReaction.findMany({ where:{userId:actor,post:{author:active}}, orderBy:{createdAt:'desc'},take:30,select:{post:{select:{tags:true}}} });
      for (const reaction of history) for (const tag of reaction.post.tags) interests.add(tag);
      const score = (row: typeof rows[number]) => (row.author.communityFollowers.length ? 3 : 0) + (viewer?.major && row.author.major.toLowerCase() === viewer.major.toLowerCase() ? 2 : 0) + row.tags.filter(tag => interests.has(tag)).length * 3;
      rows.sort((a,b) => score(b)-score(a));
    }
    const offset = personalized ? (page-1)*limit : 0;
    const selected = rows.slice(offset, offset+limit);
    const refs = await this.resolveReferences(selected);
    return { items: selected.map(({ author, reactions, _count, repostOf, ...post }) => ({
      original: repostOf ? { id:repostOf.id, body:repostOf.body, author:presentAuthor(repostOf.author), attachmentCount:repostOf._count.attachments } : null,
      ...post, reference: refs.get(post.referenceKind + ':' + post.referenceId) ?? null, author: presentAuthor({ id: author.id, name: author.name, username: author.username, major: author.major, photos: author.photos }),
      followingAuthor: author.communityFollowers.length > 0, myReactions: reactions.map(r => r.type),
      commentCount: _count.comments, reactionCount: _count.reactions,
    })), hasMore: rows.length > offset + limit };
  }

  async create(actor: string, dto: CommunityPostDto, files: CommunityUpload[] = []) {
    const body = files.length && !dto.body.trim() ? '' : communityBody(dto.body, 4000);
    if (files.length > COMMUNITY_FILE_COUNT) throw new BadRequestException('Too many attachments');
    const reference = await this.referenceFields(dto);
    const attachments = await Promise.all(files.map(prepareCommunityFile));
    return this.prisma.communityPost.create({ data: { authorId: actor, type: dto.type, body, tags: communityTags(body),
      ...reference, ...(attachments.length ? { attachments: { create: attachments } } : {}) }, select: { id: true } });
  }

  async edit(actor: string, id: string, dto: CommunityPostDto) {
    const body = communityBody(dto.body, 4000);
    const reference = await this.referenceFields(dto);
    const result = await this.prisma.communityPost.updateMany({ where: { id, authorId: actor, repostOfId: null },
      data: { body, type: dto.type, tags: communityTags(body), ...reference, ...(dto.type !== 'QUESTION' ? { acceptedCommentId: null } : {}) } });
    if (!result.count) throw new NotFoundException('Post not found');
    return { updated: true };
  }

  async remove(actor: string, id: string) {
    const result = await this.prisma.communityPost.deleteMany({ where: { id, authorId: actor } });
    if (!result.count) throw new NotFoundException('Post not found');
    return { deleted: true };
  }

  private async requirePost(id: string) {
    if (!await this.prisma.communityPost.findFirst({ where: { id, author: active, OR: [{ repostOfId: null }, { repostOf: { author: active } }] }, select: { id: true } }))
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

  private async resolveReferences(rows: { referenceKind: string | null; referenceId: string | null }[]) {
    const ids = (kind: string) => [...new Set(rows.filter(r => r.referenceKind === kind && r.referenceId).map(r => r.referenceId!))];
    const projectIds = ids('PROJECT').filter(x => uuid.test(x));
    const listingIds = ids('LISTING').filter(x => uuid.test(x));
    const catalogIds = ids('COMPONENT');
    const [projects, listings, components] = await Promise.all([
      projectIds.length ? this.prisma.project.findMany({ where: { ...publicProject, id: { in: projectIds } }, select: { id:true, title:true } }) : [],
      listingIds.length ? this.prisma.marketplaceListing.findMany({ where: { ...publicListing, id: { in: listingIds } }, select: { id:true, title:true } }) : [],
      catalogIds.length ? this.prisma.catalogComponent.findMany({ where: { id: { in: catalogIds } }, select: { id:true, name:true } }) : [],
    ]);
    const result = new Map<string, { kind:string; id:string; title:string }>();
    for (const p of projects) result.set('PROJECT:'+p.id,{kind:'PROJECT',...p});
    for (const p of listings) result.set('LISTING:'+p.id,{kind:'LISTING',...p});
    for (const p of components) result.set('COMPONENT:'+p.id,{kind:'COMPONENT',id:p.id,title:p.name});
    return result;
  }

  private async referenceFields(dto: CommunityPostDto) {
    if (!dto.referenceKind && !dto.referenceId) return {};
    if (dto.referenceKind === 'NONE' && !dto.referenceId) return { referenceKind:null, referenceId:null };
    if (!dto.referenceKind || !dto.referenceId || !['PROJECT','LISTING','COMPONENT'].includes(dto.referenceKind))
      throw new BadRequestException('Invalid shared item');
    const fields = { referenceKind:dto.referenceKind, referenceId:dto.referenceId };
    if (!(await this.resolveReferences([fields])).size) throw new NotFoundException('Shared item unavailable');
    return fields;
  }

  async searchReferences(kind: string, query: string) {
    const q = query.trim().replace(/[\\%_]/g, '\\$&');
    if (!q) return { items: [] };
    const contains = { contains:q, mode:'insensitive' as const };
    if (kind === 'PROJECT') return { items: (await this.prisma.project.findMany({ where:{...publicProject,title:contains}, orderBy:{title:'asc'}, take:20,select:{id:true,title:true} })).map(p=>({...p,kind})) };
    if (kind === 'LISTING') return { items: (await this.prisma.marketplaceListing.findMany({ where:{...publicListing,title:contains}, orderBy:{title:'asc'}, take:20,select:{id:true,title:true} })).map(p=>({...p,kind})) };
    return { items: (await this.prisma.catalogComponent.findMany({ where:{name:contains}, orderBy:{name:'asc'}, take:20,select:{id:true,name:true} })).map(p=>({id:p.id,title:p.name,kind})) };
  }

  async attachment(id: string, itemId: string) {
    const file = await this.prisma.communityAttachment.findFirst({ where: { id:itemId, postId:id, post:{author:active} },
      select:{filename:true,mime:true,size:true,bytes:true} });
    if (!file) throw new NotFoundException('Attachment unavailable');
    const { bytes, ...meta } = file;
    return { ...meta, data: Buffer.from(bytes).toString('base64') };
  }

  async removeAttachment(actor: string, postId: string, id: string) {
    const result = await this.prisma.communityAttachment.deleteMany({ where:{ id,postId,post:{authorId:actor,body:{not:''}} } });
    if (!result.count) throw new BadRequestException('Attachment unavailable; image-only posts must retain their media or be deleted');
    return { deleted:true };
  }

  async repost(actor: string, id: string) {
    const original = await this.prisma.communityPost.findFirst({ where: { id, author:active, OR:[{repostOfId:null},{repostOf:{author:active}}] }, select:{id:true,authorId:true,repostOfId:true} });
    if (!original) throw new NotFoundException('Post not found');
    const source = original.repostOfId ?? original.id;
    if (await this.prisma.communityPost.findFirst({ where:{id:source,authorId:actor},select:{id:true} }))
      throw new BadRequestException('Cannot repost your own post');
    return this.prisma.communityPost.upsert({ where:{authorId_repostOfId:{authorId:actor,repostOfId:source}},
      create:{authorId:actor,repostOfId:source,body:'',type:'GENERAL'},update:{},select:{id:true} });
  }

  async social(actor: string, id: string) {
    const user = await this.prisma.user.findFirst({where:{id,...active},select:{id:true}});
    if (!user) throw new NotFoundException('Member not found');
    const [followers,following,posts,edge] = await Promise.all([
      this.prisma.communityFollow.count({where:{followedId:id,follower:active}}),
      this.prisma.communityFollow.count({where:{followerId:id,followed:active}}),
      this.prisma.communityPost.count({where:{authorId:id,OR:[{repostOfId:null},{repostOf:{author:active}}]}}),
      this.prisma.communityFollow.findUnique({where:{followerId_followedId:{followerId:actor,followedId:id}},select:{followerId:true}}),
    ]);
    return {followers,following,posts,isFollowing:!!edge};
  }

  async connections(id: string, direction: 'followers'|'following', page=1) {
    if (!await this.prisma.user.findFirst({where:{id,...active},select:{id:true}})) throw new NotFoundException('Member not found');
    const rows = await this.prisma.communityFollow.findMany({
      where: direction === 'followers' ? {followedId:id,follower:active} : {followerId:id,followed:active},
      orderBy:[{createdAt:'desc'},{followerId:'asc'},{followedId:'asc'}],skip:(page-1)*limit,take:limit+1,
      include:{follower:{select:authorSelect},followed:{select:authorSelect}},
    });
    return {items:rows.slice(0,limit).map(row=>presentAuthor(direction === 'followers' ? row.follower : row.followed)),hasMore:rows.length>limit};
  }
}
