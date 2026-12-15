import { BadRequestException, ConflictException, ForbiddenException, HttpException, Injectable, NotFoundException } from '@nestjs/common';
import { prepareCommunityFile, COMMUNITY_FILE_COUNT, type CommunityUpload } from './community-media.js';
import type { Prisma } from '../generated/prisma/client.js';
import { reportHiddenListingReason } from '../marketplace/listing-moderation-policy.js';
import { reportHiddenProjectReason } from '../projects/project-moderation-policy.js';
import { PrismaService } from '../prisma/prisma.service.js';
import type { CommunityPostDto, CommunityFeedQuery, CommunityCommentDto, CommunityReactionDto, CommunityFollowDto, CommunityAnswerDto, CommunityReportDto, CommunityResolveDto, RestoreReportedListingDto, ContentReportsQuery } from './community.dto.js';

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
export function visibleMember(actor: string): Prisma.UserWhereInput {
  return { ...active, communityBlocks: { none: { blockedId: actor } }, communityBlockedBy: { none: { blockerId: actor } } };
}
export function visiblePost(actor: string): Prisma.CommunityPostWhereInput {
  return { hiddenAt: null, author: visibleMember(actor), repostOfId: null };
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
      AND: [visiblePost(actor)],
      ...(query.authorId ? { authorId: query.authorId } : {}),
      ...(query.postId ? { id: query.postId } : {}),
      author: { ...active, ...(query.scope === 'following' ? { communityFollowers: { some: { followerId: actor } } } : {}) },
      ...(query.type ? { type: query.type } : {}),
      ...(query.scope === 'mine' ? { authorId: actor } : {}),
      ...(query.scope === 'saved' ? { reactions: { some: { userId: actor, type: 'SAVE' } } } : {}),
      ...(query.scope === 'liked' ? { reactions: { some: { userId: actor, type: 'LIKE' } } } : {}),
      ...(q.startsWith('#') ? { tags: { has: q.slice(1).toLowerCase() } } :
        q ? { OR: [{ body: { contains: literal, mode: 'insensitive' } },
          { author: { name: { contains: literal, mode: 'insensitive' } } },
          { author: { username: { contains: literal, mode: 'insensitive' } } }] } : {}),
    };
    const personalized = query.scope === 'forYou';
    const rows = await this.prisma.communityPost.findMany({
      where, orderBy: [{ createdAt: 'desc' }, { id: 'desc' }], skip: personalized ? 0 : (page - 1) * limit, take: personalized ? 200 : limit + 1,
      include: { comments: { where:{hiddenAt:null,parentId:null,author:visibleMember(actor)},
        orderBy:[{createdAt:'desc'},{id:'desc'}], take:2,
        select:{id:true,body:true,createdAt:true,author:{select:authorSelect},
          replies:{where:{hiddenAt:null,author:visibleMember(actor)},orderBy:[{createdAt:'asc'},{id:'asc'}],take:1,
            select:{id:true,body:true,createdAt:true,parentId:true,author:{select:authorSelect}}},
          _count:{select:{replies:{where:{hiddenAt:null,author:visibleMember(actor)}}}}} },
        repostOf: { select: { id:true, body:true, author: { select:authorSelect }, _count:{select:{attachments:true}} } }, attachments: { select: attachmentSelect, orderBy: [{ createdAt: 'asc' }, { id: 'asc' }] }, author: { select: { ...authorSelect, communityFollowers: { where: { followerId: actor }, select: { followerId: true } } } }, reactions: { where: { userId: actor, type:{in:['LIKE','SAVE']} }, select: { type: true } },
        _count: { select: { comments: { where: { hiddenAt: null, author: visibleMember(actor) } },
          reactions: { where: { type: 'LIKE', user: visibleMember(actor) } } } } },
    });
    if (personalized) {
      const viewer = await this.prisma.user.findUnique({ where:{id:actor}, select:{skills:true,major:true} });
      const interests = new Set((viewer?.skills ?? []).flatMap(s => s.toLowerCase().split(/[^\p{L}\p{N}_]+/u)).filter(Boolean));
      const history = await this.prisma.communityReaction.findMany({ where:{userId:actor,post:visiblePost(actor)}, orderBy:{createdAt:'desc'},take:30,select:{post:{select:{tags:true}}} });
      for (const reaction of history) for (const tag of reaction.post.tags) interests.add(tag);
      const score = (row: typeof rows[number]) => (row.author.communityFollowers.length ? 3 : 0) + (viewer?.major && row.author.major.toLowerCase() === viewer.major.toLowerCase() ? 2 : 0) + row.tags.filter(tag => interests.has(tag)).length * 3;
      rows.sort((a,b) => score(b)-score(a));
    }
    const offset = personalized ? (page-1)*limit : 0;
    const selected = rows.slice(offset, offset+limit);
    const [refs, reactors] = await Promise.all([
      this.resolveReferences(selected),
      selected.length ? this.prisma.communityReaction.groupBy({by:['postId','userId'],
        where:{postId:{in:selected.map(p=>p.id)},type:'LIKE',user:visibleMember(actor)}}) : [],
    ]);
    const people = new Map<string,number>();
    for (const row of reactors) people.set(row.postId,(people.get(row.postId) ?? 0)+1);
    return { items: selected.map(({ author, reactions, _count, repostOf, comments, ...post }) => ({
      recentComments: comments.map(({author,_count,replies,...comment})=>({...comment,replyCount:_count.replies,author:presentAuthor(author),replies:replies.map(({author,...reply})=>({...reply,author:presentAuthor(author)}))})),
      reactingPeopleCount: people.get(post.id) ?? 0,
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
    return this.limited(actor, 'post', tx => tx.communityPost.create({ data: { authorId: actor, type: dto.type, body, tags: communityTags(body),
      ...reference, ...(attachments.length ? { attachments: { create: attachments } } : {}) }, select: { id: true } }));
  }

  async edit(actor: string, id: string, dto: CommunityPostDto) {
    const body = communityBody(dto.body, 4000);
    const reference = await this.referenceFields(dto);
    const result = await this.prisma.communityPost.updateMany({ where: { id, authorId: actor, repostOfId: null, hiddenAt: null },
      data: { body, type: dto.type, tags: communityTags(body), ...reference, ...(dto.type !== 'QUESTION' ? { acceptedCommentId: null } : {}) } });
    if (!result.count) throw new NotFoundException('Post not found');
    return { updated: true };
  }

  async remove(actor: string, id: string) {
    const result = await this.prisma.communityPost.deleteMany({ where: { id, authorId: actor } });
    if (!result.count) throw new NotFoundException('Post not found');
    return { deleted: true };
  }

  private async requirePost(actor: string, id: string) {
    if (!await this.prisma.communityPost.findFirst({ where: { id, ...visiblePost(actor) }, select: { id: true } }))
      throw new NotFoundException('Post not found');
  }

  async react(actor: string, id: string, dto: CommunityReactionDto) {
    await this.requirePost(actor, id);
    if (dto.type !== 'LIKE' && dto.type !== 'SAVE') throw new BadRequestException('Reaction no longer supported');
    const key = { postId: id, userId: actor, type: dto.type };
    if (dto.active) await this.prisma.communityReaction.upsert({ where: { postId_userId_type: key }, create: key, update: {} });
    else await this.prisma.communityReaction.deleteMany({ where: key });
    return { active: dto.active };
  }

  async likes(actor: string, id: string, page = 1) {
    await this.requirePost(actor, id);
    const rows = await this.prisma.communityReaction.findMany({
      where: { postId: id, type: 'LIKE', user: visibleMember(actor) },
      orderBy: [{ createdAt: 'desc' }, { userId: 'asc' }],
      skip: (page - 1) * limit, take: limit + 1,
      select: { user: { select: authorSelect } },
    });
    return { items: rows.slice(0, limit).map(row => presentAuthor(row.user)), hasMore: rows.length > limit };
  }

  async comments(actor: string, id: string, page = 1) {
    const post = await this.prisma.communityPost.findFirst({ where: { id, ...visiblePost(actor) }, select: { acceptedCommentId: true } });
    if (!post) throw new NotFoundException('Post not found');
    const rows = await this.prisma.communityComment.findMany({ where: { postId: id, hiddenAt: null, author: visibleMember(actor) },
      orderBy: [{ createdAt: 'asc' }, { id: 'asc' }], skip: (page - 1) * limit, take: limit + 1,
      include: { likes:{where:{userId:actor},select:{userId:true}}, _count:{select:{likes:{where:{user:visibleMember(actor)}}}}, author: { select: authorSelect }, parent: { select: { hiddenAt: true, author: { select: { username: true, status: true, emailVerifiedAt: true, communityBlocks: { where: { blockedId: actor }, select: { blockedId:true } }, communityBlockedBy: { where: { blockerId: actor }, select: { blockerId:true } } } } } } } });
    return { items: rows.slice(0, limit).map(({ author, parent, likes, _count, ...comment }) => ({ ...comment, liked:likes.length>0, likeCount:_count.likes, author: presentAuthor(author),
      parentUsername: parent?.hiddenAt === null && parent.author.status === 'ACTIVE' && parent.author.emailVerifiedAt && !parent.author.communityBlocks.length && !parent.author.communityBlockedBy.length ? parent.author.username : null,
      accepted: comment.id === post.acceptedCommentId })), hasMore: rows.length > limit };
  }

  async comment(actor: string, id: string, dto: CommunityCommentDto) {
    await this.requirePost(actor, id);
    const body = communityBody(dto.body, 2000);
    if (dto.parentId && !await this.prisma.communityComment.findFirst({ where: { id: dto.parentId, postId: id, hiddenAt: null, author: visibleMember(actor) }, select: { id: true } })) {
      throw new NotFoundException('Comment not found');
    }
    return this.limited(actor, 'comment', tx => tx.communityComment.create({ data: { postId: id, authorId: actor, body, parentId: dto.parentId }, select: { id: true } }));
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
    if (!await this.prisma.user.findFirst({ where: { id, ...visibleMember(actor) }, select: { id: true } }))
      throw new NotFoundException('Member not found');
    await this.prisma.communityFollow.upsert({ where: { followerId_followedId: key }, create: key, update: {} });
    return { active: true };
  }

  async answer(actor: string, id: string, dto: CommunityAnswerDto) {
    const post = await this.prisma.communityPost.findFirst({ where: { id, authorId: actor, type: 'QUESTION', hiddenAt: null }, select: { id: true } });
    if (!post) throw new NotFoundException('Question not found');
    if (dto.active && !await this.prisma.communityComment.findFirst({ where: { id: dto.commentId, postId: id, parentId: null, hiddenAt: null, author: visibleMember(actor) }, select: { id: true } }))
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
      this.prisma.communityPost.findMany({ where: { ...visiblePost(actor), createdAt: { gte: new Date(Date.now() - 7 * 86400000) } },
        orderBy: [{ createdAt: 'desc' }, { id: 'desc' }], take: 500, select: { tags: true } }),
      this.prisma.user.findMany({ where: { ...visibleMember(actor), id: { not: actor }, communityFollowers: { none: { followerId: actor } } },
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
      projectIds.length ? this.prisma.project.findMany({ where: { ...publicProject, id: { in: projectIds } },
        select: { id:true, title:true, shortDescription:true, university:true,
          media:{where:{type:'IMAGE',storageKey:{not:null}},orderBy:[{isCover:'desc'},{sortOrder:'asc'},{id:'asc'}],take:1,select:{id:true}} } }) : [],
      listingIds.length ? this.prisma.marketplaceListing.findMany({ where: { ...publicListing, id: { in: listingIds } },
        select: { id:true,title:true,description:true,priceIls:true,imageFiles:true,itemCondition:true } }) : [],
      catalogIds.length ? this.prisma.catalogComponent.findMany({ where: { id: { in: catalogIds } },
        select: { id:true,name:true,description:true,priceNis:true,imageUrl:true,supplierName:true } }) : [],
    ]);
    const result = new Map<string, { kind:string; id:string; title:string; description:string; imageUrl:string|null; price:string|null; detail:string }>();
    for (const p of projects) result.set('PROJECT:'+p.id,{kind:'PROJECT',id:p.id,title:p.title,
      description:p.shortDescription,imageUrl:p.media[0] ? '/projects/'+p.id+'/images/'+p.media[0].id : null,price:null,detail:p.university});
    for (const p of listings) result.set('LISTING:'+p.id,{kind:'LISTING',id:p.id,title:p.title,
      description:p.description.slice(0,300),imageUrl:p.imageFiles[0] ? '/marketplace/'+p.id+'/images/'+p.imageFiles[0] : null,
      price:p.priceIls.toString(),detail:p.itemCondition});
    for (const p of components) result.set('COMPONENT:'+p.id,{kind:'COMPONENT',id:p.id,title:p.name,
      description:p.description.slice(0,300),imageUrl:p.imageUrl,price:p.priceNis?.toString() ?? null,detail:p.supplierName});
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

  async attachment(actor: string, id: string, itemId: string) {
    const file = await this.prisma.communityAttachment.findFirst({ where: { id:itemId, postId:id, post:visiblePost(actor) },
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

  async repost(_actor: string, _id: string) {
    throw new BadRequestException('Reposting is disabled');
  }

  async likeComment(actor:string,id:string,active:boolean) {
    const comment = await this.prisma.communityComment.findFirst({where:{id,hiddenAt:null,author:visibleMember(actor),post:visiblePost(actor)},select:{id:true}});
    if (!comment) throw new NotFoundException('Comment not found');
    const key = {commentId:id,userId:actor};
    if (active) await this.prisma.communityCommentLike.upsert({where:{commentId_userId:key},create:key,update:{}});
    else await this.prisma.communityCommentLike.deleteMany({where:key});
    return {active};
  }

  async social(actor: string, id: string) {
    const user = await this.prisma.user.findFirst({where:{id,...visibleMember(actor)},select:{id:true}});
    if (!user) throw new NotFoundException('Member not found');
    const [followers,following,posts,edge] = await Promise.all([
      this.prisma.communityFollow.count({where:{followedId:id,follower:visibleMember(actor)}}),
      this.prisma.communityFollow.count({where:{followerId:id,followed:visibleMember(actor)}}),
      this.prisma.communityPost.count({where:{authorId:id,...visiblePost(actor)}}),
      this.prisma.communityFollow.findUnique({where:{followerId_followedId:{followerId:actor,followedId:id}},select:{followerId:true}}),
    ]);
    return {followers,following,posts,isFollowing:!!edge};
  }

  async connections(actor: string, id: string, direction: 'followers'|'following', page=1) {
    if (!await this.prisma.user.findFirst({where:{id,...visibleMember(actor)},select:{id:true}})) throw new NotFoundException('Member not found');
    const rows = await this.prisma.communityFollow.findMany({
      where: direction === 'followers' ? {followedId:id,follower:visibleMember(actor)} : {followerId:id,followed:visibleMember(actor)},
      orderBy:[{createdAt:'desc'},{followerId:'asc'},{followedId:'asc'}],skip:(page-1)*limit,take:limit+1,
      include:{follower:{select:authorSelect},followed:{select:authorSelect}},
    });
    return {items:rows.slice(0,limit).map(row=>presentAuthor(direction === 'followers' ? row.follower : row.followed)),hasMore:rows.length>limit};
  }

  private async limited<T>(actor: string, kind: 'post'|'comment', write: (tx: Prisma.TransactionClient) => Promise<T>): Promise<T> {
    return this.prisma.$transaction(async tx => {
      await tx.$queryRaw`SELECT "id" FROM "User" WHERE "id" = ${actor}::uuid FOR UPDATE`;
      const where = { authorId:actor, createdAt:{gte:new Date(Date.now()-60000)} };
      const count = kind === 'post' ? await tx.communityPost.count({where}) : await tx.communityComment.count({where});
      if (count >= (kind === 'post' ? 5 : 12)) throw new HttpException('Too many submissions. Try again shortly.',429);
      return write(tx);
    });
  }

  async block(actor: string, id: string, blocked: boolean) {
    if (actor === id) throw new BadRequestException('Cannot block yourself');
    if (!blocked) {
      await this.prisma.communityBlock.deleteMany({where:{blockerId:actor,blockedId:id}});
      return {blocked:false};
    }
    if (!await this.prisma.user.findUnique({where:{id},select:{id:true}})) throw new NotFoundException('Member not found');
    await this.prisma.$transaction(async tx => {
      await tx.communityBlock.upsert({where:{blockerId_blockedId:{blockerId:actor,blockedId:id}},create:{blockerId:actor,blockedId:id},update:{}});
      await tx.communityFollow.deleteMany({where:{OR:[{followerId:actor,followedId:id},{followerId:id,followedId:actor}]}});
    });
    return {blocked:true};
  }

  async blocked(actor: string, page=1) {
    const rows = await this.prisma.communityBlock.findMany({where:{blockerId:actor},orderBy:[{createdAt:'desc'},{blockedId:'asc'}],
      skip:(page-1)*limit,take:limit+1,include:{blocked:{select:authorSelect}}});
    return {items:rows.slice(0,limit).map(r=>presentAuthor(r.blocked)),hasMore:rows.length>limit};
  }

  async report(actor: string, kind: 'POST'|'COMMENT'|'LISTING', id: string, dto: CommunityReportDto) {
    const target = kind === 'LISTING'
      ? await this.prisma.marketplaceListing.findFirst({where:{id,...publicListing,seller:visibleMember(actor)},select:{sellerId:true}}).then(row=>row ? {authorId:row.sellerId} : null)
      : kind === 'POST'
      ? await this.prisma.communityPost.findFirst({where:{id,...visiblePost(actor)},select:{authorId:true}})
      : await this.prisma.communityComment.findFirst({where:{id,hiddenAt:null,author:visibleMember(actor),post:visiblePost(actor)},select:{authorId:true}});
    if (!target) throw new NotFoundException('Content not found');
    if (target.authorId === actor) throw new BadRequestException('Cannot report your own content');
    const key = {reporterId:actor,targetKind:kind,targetId:id};
    return this.prisma.communityReport.upsert({where:{reporterId_targetKind_targetId:key},
      create:{...key,reason:dto.reason,detail:dto.detail?.trim() ?? ''},update:{},select:{id:true,resolvedAt:true}});
  }

  private moderator(role: string) {
    if (role !== 'ADMIN' && role !== 'OWNER') throw new ForbiddenException('Moderator required');
  }

  async reports(role: string, query: ContentReportsQuery = {}) {
    this.moderator(role);
    const communityKinds = ['POST','COMMENT'];
    const projectKinds = ['PROJECT','PROJ_COMMENT'];
    const marketplaceKinds = ['LISTING'];
    const page = query.page ?? 1;
    const size = 20;
    const resolved = query.status === 'resolved';
    const where: Prisma.CommunityReportWhereInput = {
      resolvedAt: resolved ? {not:null} : null,
      targetKind: {in: query.scope === 'community' ? communityKinds : query.scope === 'projects' ? projectKinds : query.scope === 'marketplace' ? marketplaceKinds : [...communityKinds,...projectKinds,...marketplaceKinds]},
    };
    const [rows, communityPending, projectPending, marketplacePending] = await Promise.all([
      this.prisma.communityReport.findMany({where,
        orderBy: resolved ? [{resolvedAt:'desc'},{id:'desc'}] : [{createdAt:'asc'},{id:'asc'}],
        skip:(page-1)*size,take:size+1,include:{reporter:{select:{name:true}}}}),
      this.prisma.communityReport.count({where:{resolvedAt:null,targetKind:{in:communityKinds}}}),
      this.prisma.communityReport.count({where:{resolvedAt:null,targetKind:{in:projectKinds}}}),
      this.prisma.communityReport.count({where:{resolvedAt:null,targetKind:{in:marketplaceKinds}}}),
    ]);
    const posts = await this.prisma.communityPost.findMany({where:{id:{in:rows.filter(r=>r.targetKind==='POST').map(r=>r.targetId)}},
      select:{id:true,body:true,hiddenAt:true,author:{select:{name:true}},_count:{select:{attachments:true}}}});
    const comments = await this.prisma.communityComment.findMany({where:{id:{in:rows.filter(r=>r.targetKind==='COMMENT').map(r=>r.targetId)}},
      select:{id:true,body:true,hiddenAt:true,author:{select:{name:true}}}});
    const projects = await this.prisma.project.findMany({
      where: {id:{in:rows.filter(r=>r.targetKind==='PROJECT').map(r=>r.targetId)}},
      select: {id:true,title:true,shortDescription:true,status:true,archivedAt:true,owner:{select:{name:true}}},
    });
    const projectComments = await this.prisma.projectComment.findMany({
      where: {id:{in:rows.filter(r=>r.targetKind==='PROJ_COMMENT').map(r=>r.targetId)}},
      select: {id:true,body:true,hiddenAt:true,user:{select:{name:true}},project:{select:{title:true}}},
    });
    const listingIds = rows.filter(r=>r.targetKind==='LISTING').map(r=>r.targetId);
    const listings = listingIds.length ? await this.prisma.marketplaceListing.findMany({where:{id:{in:listingIds}},
      select:{id:true,title:true,description:true,status:true,availability:true,rejectionReason:true,revision:true,seller:{select:{name:true,status:true,emailVerifiedAt:true}},priceIls:true,quantityAvailable:true}}) : [];
    return {hasMore:rows.length>size, pendingCounts:{community:communityPending,projects:projectPending,marketplace:marketplacePending}, items:rows.slice(0,size).map(({reporter,...r})=>{
      const target = r.targetKind==='POST' ? posts.find(x=>x.id===r.targetId)
        : r.targetKind==='COMMENT' ? comments.find(x=>x.id===r.targetId)
        : r.targetKind==='PROJECT' ? projects.filter(x=>x.id===r.targetId).map(x=>({
          id:x.id, body:x.title+'\n'+x.shortDescription, author:x.owner,
          hiddenAt:x.archivedAt ?? (x.status==='APPROVED'?null:new Date(0)),
        }))[0]
        : r.targetKind==='PROJ_COMMENT' ? projectComments.filter(x=>x.id===r.targetId).map(x=>({
          id:x.id, body:x.project.title+'\n'+x.body, author:x.user, hiddenAt:x.hiddenAt,
        }))[0] : r.targetKind==='LISTING' ? listings.filter(x=>x.id===r.targetId).map(x=>({
          id:x.id,body:x.title+'\n'+x.priceIls+' ILS · '+x.quantityAvailable+' units\n'+x.description,author:{name:x.seller.name},
          hiddenAt:x.status==='APPROVED' && x.availability==='AVAILABLE'?null:new Date(0),
          revision:x.revision,
          canRestore:role==='OWNER' && r.resolution==='HIDE' && x.status==='REJECTED' &&
            x.rejectionReason===reportHiddenListingReason && x.availability==='AVAILABLE' &&
            x.quantityAvailable>0 && x.seller.status==='ACTIVE' && x.seller.emailVerifiedAt!=null,
        }))[0] : null;
      return {...r,reporterName:reporter.name,target:target ?? null};
    })};
  }

  async resolve(actor: string, role: string, id: string, dto: CommunityResolveDto) {
    this.moderator(role);
    return this.prisma.$transaction(async tx => {
      const report = await tx.communityReport.findFirst({where:{id,resolvedAt:null}});
      if (!report) throw new NotFoundException('Report not found');
      const now = new Date();
      const claimed = await tx.communityReport.updateMany({where:{id,resolvedAt:null},data:{resolvedAt:now,resolvedBy:actor,resolution:dto.action}});
      if (!claimed.count) throw new NotFoundException('Report not found');
      if (dto.action === 'HIDE') {
        if (report.targetKind === 'POST') await tx.communityPost.updateMany({where:{id:report.targetId},data:{hiddenAt:now}});
        else if (report.targetKind === 'COMMENT') {
          await tx.communityComment.updateMany({where:{id:report.targetId},data:{hiddenAt:now}});
          await tx.communityPost.updateMany({where:{acceptedCommentId:report.targetId},data:{acceptedCommentId:null}});
        } else if (report.targetKind === 'PROJECT') {
          await tx.project.updateMany({
            where:{id:report.targetId,status:'APPROVED',archivedAt:null},
            data:{status:'REJECTED',publishedAt:null,rejectionReason:reportHiddenProjectReason,revision:{increment:1}},
          });
          await tx.adminAuditEvent.create({data:{actorId:actor,actorRole:role as 'ADMIN'|'OWNER',
            action:'project.report.hidden',targetId:report.targetId,detail:'Report '+report.id}});
        } else if (report.targetKind === 'LISTING') {
          const hidden = await tx.marketplaceListing.updateMany({
            where:{id:report.targetId,status:'APPROVED',availability:'AVAILABLE'},
            data:{status:'REJECTED',rejectionReason:reportHiddenListingReason,revision:{increment:1}},
          });
          if (hidden.count!==1) throw new BadRequestException('Listing is no longer public');
          await tx.adminAuditEvent.create({data:{actorId:actor,actorRole:role as 'ADMIN'|'OWNER',
            action:'listing.report.hidden',targetId:report.targetId,detail:'Report '+report.id}});
        } else if (report.targetKind === 'PROJ_COMMENT') {
          await tx.projectComment.updateMany({where:{id:report.targetId,hiddenAt:null},data:{hiddenAt:now}});
          await tx.adminAuditEvent.create({data:{actorId:actor,actorRole:role as 'ADMIN'|'OWNER',
            action:'project.comment.hidden',targetId:report.targetId,detail:'Report '+report.id}});
        } else throw new BadRequestException('Unknown report target');
        await tx.communityReport.updateMany({where:{targetKind:report.targetKind,targetId:report.targetId,resolvedAt:null},data:{resolvedAt:now,resolvedBy:actor,resolution:'HIDE'}});
      }
      return {resolved:true};
    });
  }

  async restoreReportedListing(actor: string, role: string, reportId: string, dto: RestoreReportedListingDto) {
    if (role !== 'OWNER') throw new ForbiddenException('Platform owner required');
    const reason = communityBody(dto.reason, 500);
    if (!Number.isInteger(dto.revision) || dto.revision < 0) throw new BadRequestException('Invalid listing revision');
    return this.prisma.$transaction(async tx => {
      const report = await tx.communityReport.findFirst({
        where:{id:reportId,targetKind:'LISTING',resolution:'HIDE',resolvedAt:{not:null}},
        select:{targetId:true},
      });
      if (!report) throw new NotFoundException('Hidden listing report not found');
      const latest = await tx.adminAuditEvent.findFirst({
        where:{targetId:report.targetId,action:{in:['listing.report.hidden','listing.report.restored','listing.approved','listing.rejected']}},
        orderBy:[{createdAt:'desc'},{id:'desc'}],select:{action:true},
      });
      if (latest?.action !== 'listing.report.hidden') throw new ConflictException('Listing was not most recently hidden by a report');
      const restored = await tx.marketplaceListing.updateMany({
        where:{id:report.targetId,revision:dto.revision,status:'REJECTED',availability:'AVAILABLE',
          rejectionReason:reportHiddenListingReason,quantityAvailable:{gt:0},seller:active},
        data:{status:'APPROVED',rejectionReason:null,revision:{increment:1}},
      });
      if (restored.count!==1) throw new ConflictException('Listing is no longer eligible for restoration; refresh and retry');
      await tx.adminAuditEvent.create({data:{actorId:actor,actorRole:role,action:'listing.report.restored',
        targetId:report.targetId,detail:'Report '+reportId+' · '+reason}});
      // Keep the original report resolution as historical evidence.
      return {restored:true,id:report.targetId,revision:dto.revision+1};
    });
  }

  async activity(actor: string) {
    const snapshot = new Date();
    const since = new Date(snapshot.getTime()-14*86400000);
    const viewer = await this.prisma.user.findUnique({where:{id:actor},select:{username:true,communityActivitySeenAt:true}});
    if (!viewer) throw new NotFoundException('Member not found');
    const dates = {gte:since,lte:snapshot};
    const member = visibleMember(actor);
    const post = visiblePost(actor);
    const mention = {contains:'@'+viewer.username.replace(/[\\%_]/g,'\\$&'),mode:'insensitive' as const};
    const mentioned = (body:string) => (body.match(/@[a-zA-Z0-9][a-zA-Z0-9._]{2,39}/g) ?? [])
      .some(token=>token.slice(1).toLowerCase()===viewer.username.toLowerCase());
    const [reactions,comments,follows,mentions] = await Promise.all([
      this.prisma.communityReaction.findMany({where:{createdAt:dates,userId:{not:actor},user:member,type:'LIKE',post:{...post,authorId:actor}},
        orderBy:[{createdAt:'desc'},{postId:'asc'},{userId:'asc'},{type:'asc'}],take:150,select:{postId:true,userId:true,type:true,createdAt:true,user:{select:authorSelect},post:{select:{body:true}}}}),
      this.prisma.communityComment.findMany({where:{createdAt:dates,hiddenAt:null,authorId:{not:actor},author:member,post,
        OR:[{post:{authorId:actor}},{parent:{authorId:actor,hiddenAt:null}},{body:mention}]},
        orderBy:{createdAt:'desc'},take:100,select:{id:true,postId:true,body:true,createdAt:true,author:{select:authorSelect},
          post:{select:{authorId:true,body:true}},parent:{select:{authorId:true,hiddenAt:true}}}}),
      this.prisma.communityFollow.findMany({where:{createdAt:dates,followedId:actor,follower:member},
        orderBy:{createdAt:'desc'},take:50,select:{followerId:true,createdAt:true,follower:{select:authorSelect}}}),
      this.prisma.communityPost.findMany({where:{...post,createdAt:dates,authorId:{not:actor},body:mention},
        orderBy:{createdAt:'desc'},take:100,select:{id:true,body:true,createdAt:true,author:{select:authorSelect}}}),
    ]);
    const preview = (body:string | undefined) => Array.from((body ?? '').replace(/\s+/g,' ').trim()).slice(0,100).join('');
    const grouped = new Map<string, {id:string;kind:string;postId:string;createdAt:Date;author:ReturnType<typeof presentAuthor>;reactionTypes:string[];preview:string}>();
    for (const r of reactions) {
      const id = 'reaction:'+r.postId+':'+r.userId;
      const existing = grouped.get(id);
      if (existing) {
        if (!existing.reactionTypes.includes(r.type)) existing.reactionTypes.push(r.type);
        if (r.createdAt > existing.createdAt) existing.createdAt = r.createdAt;
      } else {
        grouped.set(id,{id,kind:'REACTION',postId:r.postId,createdAt:r.createdAt,author:presentAuthor(r.user),reactionTypes:[r.type],preview:preview(r.post?.body)});
      }
    }
    const rows = [
      ...grouped.values(),
      ...comments.filter(c=>c.post.authorId===actor || (c.parent?.authorId===actor && c.parent.hiddenAt===null) || mentioned(c.body))
        .map(c=>({id:'comment:'+c.id,kind:c.parent?.authorId===actor && c.parent.hiddenAt===null ? 'REPLY' : mentioned(c.body)?'MENTION':'COMMENT',postId:c.postId,commentId:c.id,createdAt:c.createdAt,author:presentAuthor(c.author),preview:preview(c.body)})),
      ...follows.map(f=>({id:'follow:'+f.followerId,kind:'FOLLOW',postId:null,createdAt:f.createdAt,author:presentAuthor(f.follower)})),
      ...mentions.filter(p=>mentioned(p.body)).map(p=>({id:'mention:'+p.id,kind:'MENTION',postId:p.id,createdAt:p.createdAt,author:presentAuthor(p.author),preview:preview(p.body)})),
    ].sort((a,b)=>b.createdAt.getTime()-a.createdAt.getTime() || a.id.localeCompare(b.id)).slice(0,50)
      .map(row=>({...row,unread:!viewer.communityActivitySeenAt || row.createdAt>viewer.communityActivitySeenAt}));
    return {items:rows,unread:rows.filter(row=>row.unread).length,snapshot:snapshot.toISOString()};
  }

  async markActivityRead(actor:string, through:string) {
    const date = new Date(through);
    if (!Number.isFinite(date.getTime()) || date > new Date()) throw new BadRequestException('Invalid activity timestamp');
    await this.prisma.user.updateMany({where:{id:actor,OR:[{communityActivitySeenAt:null},{communityActivitySeenAt:{lt:date}}]},
      data:{communityActivitySeenAt:date}});
    return {updated:true};
  }
}
