import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import type { Prisma } from '../generated/prisma/client.js';
import { memberPhotoSelect, presentMember } from '../auth/member-identity.js';
import { PrismaService } from '../prisma/prisma.service.js';
import { CommunityService, visibleMember, visiblePost } from './community.service.js';

type Activity = {
  id: string; kind: string; createdAt: Date; author?: ReturnType<typeof presentMember> | null;
  preview?: string; projectId?: string; listingId?: string; orderId?: string; postId?: string | null;
  commentId?: string; parentCommentId?: string | null;
  category: 'community' | 'projects' | 'marketplace' | 'system';
  unread?: boolean;
};

const snippet = (body: string) => Array.from(body.replace(/\s+/g,' ').trim()).slice(0,120).join('');
export function activityCategory(kind: string): Activity['category'] {
  if (kind.startsWith('PROJECT_') || kind.startsWith('TEAM_')) return 'projects';
  if (kind.startsWith('LISTING_')) return 'marketplace';
  if (kind.includes('REPORT_') || kind === 'CONTENT_HIDDEN') return 'system';
  return 'community';
}

@Injectable()
export class PlatformActivityService {
  constructor(private readonly prisma: PrismaService, private readonly community: CommunityService) {}

  async activity(actor: string) {
    const legacy = await this.community.activity(actor);
    const snapshot = new Date(legacy.snapshot);
    const dates = {gte:new Date(snapshot.getTime()-14*86400000),lte:snapshot};
    const member = visibleMember(actor);
    const project: Prisma.ProjectWhereInput = {
      status:'APPROVED',archivedAt:null,publishedAt:{not:null},owner:member,
    };
    const authored: Prisma.ProjectWhereInput = {OR:[{ownerId:actor},{members:{some:{userId:actor,status:'ACCEPTED'}}}]};
    const comment: Prisma.ProjectCommentWhereInput = {
      hiddenAt:null,user:member,project,OR:[
        {parentId:null},{parent:{hiddenAt:null,user:member}},
      ],
    };
    const communityComment: Prisma.CommunityCommentWhereInput = {
      hiddenAt:null,author:member,post:visiblePost(actor),OR:[
        {parentId:null},{parent:{hiddenAt:null,author:member}},
      ],
    };
    const [viewer,likes,comments,commentLikes,communityLikes,decisions] = await Promise.all([
      this.prisma.user.findUnique({where:{id:actor},select:{communityActivitySeenAt:true}}),
      this.prisma.projectReaction.findMany({
        where:{createdAt:dates,type:'LIKE',userId:{not:actor},user:member,project:{...project,...authored}},
        orderBy:[{createdAt:'desc'},{projectId:'asc'},{userId:'asc'}],take:100,
        select:{projectId:true,userId:true,createdAt:true,user:{select:memberPhotoSelect},project:{select:{title:true}}},
      }),
      this.prisma.projectComment.findMany({
        where:{...comment,createdAt:dates,userId:{not:actor},AND:[{OR:[
          {project:authored},{parent:{userId:actor,hiddenAt:null}},
        ]}]},
        orderBy:[{createdAt:'desc'},{id:'asc'}],take:100,
        select:{id:true,projectId:true,parentId:true,createdAt:true,body:true,user:{select:memberPhotoSelect},
          project:{select:{title:true}},parent:{select:{userId:true}}},
      }),
      this.prisma.projectCommentLike.findMany({
        where:{createdAt:dates,userId:{not:actor},user:member,comment:{...comment,userId:actor}},
        orderBy:[{createdAt:'desc'},{commentId:'asc'},{userId:'asc'}],take:100,
        select:{commentId:true,userId:true,createdAt:true,user:{select:memberPhotoSelect},
          comment:{select:{projectId:true,parentId:true,body:true}}},
      }),
      this.prisma.communityCommentLike.findMany({
        where:{createdAt:dates,userId:{not:actor},user:member,comment:{...communityComment,authorId:actor}},
        orderBy:[{createdAt:'desc'},{commentId:'asc'},{userId:'asc'}],take:100,
        select:{commentId:true,userId:true,createdAt:true,user:{select:memberPhotoSelect},
          comment:{select:{postId:true,body:true}}},
      }),
      this.prisma.platformNotification.findMany({
        where:{recipientId:actor,createdAt:{gte:new Date(snapshot.getTime()-90*86400000),lte:snapshot}},
        orderBy:[{createdAt:'desc'},{id:'asc'}],take:150,
      }),
    ]);
    if (!viewer) throw new NotFoundException('Member not found');
    const actorIds = [...new Set(decisions.flatMap(row=>row.actorId ? [row.actorId] : []))];
    const actors = actorIds.length ? await this.prisma.user.findMany({
      where:{...member,id:{in:actorIds}},select:memberPhotoSelect,
    }) : [];
    const people = new Map(actors.map(row=>[row.id,presentMember(row)]));
    const rows: Activity[] = [
      ...legacy.items.map(row=>({...row,category:'community' as const})),
      ...likes.map(row=>({id:'project-like:'+row.projectId+':'+row.userId,kind:'PROJECT_LIKE',
        category:'projects' as const,createdAt:row.createdAt,projectId:row.projectId,
        author:presentMember(row.user),preview:row.project.title})),
      ...comments.map(row=>({id:'project-comment:'+row.id,kind:row.parent?.userId===actor?'PROJECT_REPLY':'PROJECT_COMMENT',
        category:'projects' as const,createdAt:row.createdAt,projectId:row.projectId,commentId:row.id,parentCommentId:row.parentId,
        author:presentMember(row.user),preview:snippet(row.body.trim() ? row.body+' · '+row.project.title : row.project.title)})),
      ...commentLikes.map(row=>({id:'project-comment-like:'+row.commentId+':'+row.userId,kind:'PROJECT_COMMENT_LIKE',
        category:'projects' as const,createdAt:row.createdAt,projectId:row.comment.projectId,commentId:row.commentId,parentCommentId:row.comment.parentId,
        author:presentMember(row.user),preview:snippet(row.comment.body)})),
      ...communityLikes.map(row=>({id:'community-comment-like:'+row.commentId+':'+row.userId,kind:'COMMENT_LIKE',
        category:'community' as const,createdAt:row.createdAt,postId:row.comment.postId,commentId:row.commentId,
        author:presentMember(row.user),preview:snippet(row.comment.body)})),
      ...decisions.map(row=>({
        id:'decision:'+row.id,kind:row.kind,category:activityCategory(row.kind),createdAt:row.createdAt,
        author:row.actorId ? people.get(row.actorId) ?? null : null,preview:row.preview,
        ...(row.targetId && activityCategory(row.kind)==='projects'?{projectId:row.targetId}:{}),
        ...(row.targetId && row.kind.startsWith('LISTING_ORDER_')?{orderId:row.targetId}:{}),
        ...(row.targetId && activityCategory(row.kind)==='marketplace' && !row.kind.startsWith('LISTING_ORDER_')?{listingId:row.targetId}:{}),
      })),
    ];
    const ordered = rows.sort((a,b)=>b.createdAt.getTime()-a.createdAt.getTime() || a.id.localeCompare(b.id)).slice(0,150);
    const receipts = ordered.length ? await this.prisma.activityReceipt.findMany({
      where:{userId:actor,eventKey:{in:ordered.map(row=>row.id)}},select:{eventKey:true,readAt:true},
    }) : [];
    const seen = new Map(receipts.map(row=>[row.eventKey,row.readAt]));
    const items = ordered.map(row=>({...row,unread:
      (!viewer.communityActivitySeenAt || row.createdAt>viewer.communityActivitySeenAt) &&
      (!seen.has(row.id) || row.createdAt>seen.get(row.id)!),
    }));
    return {items,unread:items.filter(row=>row.unread).length,snapshot:legacy.snapshot};
  }

  async read(actor: string, eventKey: string, createdAt: string) {
    const {items} = await this.activity(actor);
    const row = items.find(item=>item.id===eventKey && item.createdAt.getTime()===new Date(createdAt).getTime());
    if (!row) throw new NotFoundException('Activity not found');
    await this.prisma.activityReceipt.upsert({
      where:{userId_eventKey:{userId:actor,eventKey}},
      create:{userId:actor,eventKey,readAt:row.createdAt},
      update:{},
    });
    await this.prisma.activityReceipt.updateMany({where:{userId:actor,eventKey,readAt:{lt:row.createdAt}},data:{readAt:row.createdAt}});
    return {updated:true};
  }

  async readAll(actor: string, through: string) {
    const date = new Date(through);
    if (!Number.isFinite(date.getTime()) || date>new Date()) throw new BadRequestException('Invalid activity timestamp');
    return this.community.markActivityRead(actor,through);
  }
}
