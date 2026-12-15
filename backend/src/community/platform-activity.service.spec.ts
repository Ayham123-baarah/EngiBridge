import { describe,it,expect,vi } from 'vitest';
import type { PrismaService } from '../prisma/prisma.service.js';
import type { CommunityService } from './community.service.js';
import { PlatformActivityService, activityCategory } from './platform-activity.service.js';

const now=new Date('2026-12-14T12:00:00Z');
const earlier=new Date(now.getTime()-1000);
const person={id:'peer',name:'Peer',username:'peer',status:'ACTIVE',photos:[]};
function fixture() {
  const empty=()=>({findMany:vi.fn().mockResolvedValue([])});
  const prisma={
    user:{findUnique:vi.fn().mockResolvedValue({communityActivitySeenAt:null}),findMany:vi.fn().mockResolvedValue([])},
    projectReaction:{findMany:vi.fn().mockResolvedValue([{projectId:'p',userId:'peer',createdAt:earlier,user:person,project:{title:'CNC'}}])},
    projectComment:empty(),projectCommentLike:empty(),communityCommentLike:empty(),
    platformNotification:{findMany:vi.fn().mockResolvedValue([{id:'decision',recipientId:'viewer',kind:'PROJECT_APPROVED',createdAt:now,targetId:'p',preview:'CNC',actorId:null}])},
    activityReceipt:{...empty(),upsert:vi.fn().mockResolvedValue({}),updateMany:vi.fn().mockResolvedValue({count:1})},
  };
  const community={activity:vi.fn().mockResolvedValue({items:[],snapshot:now.toISOString(),unread:0}),markActivityRead:vi.fn().mockResolvedValue({updated:true})};
  return {prisma,community,service:new PlatformActivityService(prisma as unknown as PrismaService,community as unknown as CommunityService)};
}
describe('Platform activity',()=>{
  it('merges decisions and live project likes, scoped to the recipient',async()=>{
    const {service,prisma}=fixture();
    const result=await service.activity('viewer');
    expect(result.items.map(row=>row.kind)).toEqual(['PROJECT_APPROVED','PROJECT_LIKE']);
    expect(result.unread).toBe(2);
    expect(prisma.platformNotification.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where:expect.objectContaining({recipientId:'viewer'}),
    }));
    expect(prisma.projectReaction.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where:expect.objectContaining({type:'LIKE',userId:{not:'viewer'},project:expect.objectContaining({
        status:'APPROVED',archivedAt:null,OR:[{ownerId:'viewer'},{members:{some:{userId:'viewer',status:'ACCEPTED'}}}],
      })}),
    }));
    expect(activityCategory('LISTING_REJECTED')).toBe('marketplace');
    expect(activityCategory('REPORT_DISMISSED')).toBe('system');
  });
  it('routes every purchase lifecycle event to the order rather than the listing', async () => {
    const {service,prisma}=fixture();
    const kinds=['LISTING_ORDER_CREATED','LISTING_ORDER_ACCEPTED','LISTING_ORDER_REJECTED',
      'LISTING_ORDER_CANCELLED','LISTING_ORDER_COMPLETED'];
    prisma.platformNotification.findMany.mockResolvedValue(kinds.map((kind,i)=>({
      id:'order-event-'+i,recipientId:'viewer',kind,createdAt:now,targetId:'order-id',
      preview:'Stepper motor',actorId:'peer',
    })));
    const result=await service.activity('viewer');
    const events=result.items.filter(row=>row.kind.startsWith('LISTING_ORDER_'));
    expect(events).toHaveLength(5);
    for (const event of events) {
      expect(event).toMatchObject({category:'marketplace',orderId:'order-id',unread:true});
      expect(event.listingId).toBeUndefined();
    }
    expect(prisma.platformNotification.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where:expect.objectContaining({recipientId:'viewer'}),
    }));
    await service.read('viewer','decision:order-event-0',now.toISOString());
    expect(prisma.activityReceipt.upsert).toHaveBeenCalledWith(expect.objectContaining({
      where:{userId_eventKey:{userId:'viewer',eventKey:'decision:order-event-0'}},
    }));
  });
  it('prioritizes the comment or reply text over long project titles',async()=>{
    const {service,prisma}=fixture();
    const title='Echo Vision - '+ 'Automated Recycling Sorting System '.repeat(6);
    prisma.projectComment.findMany.mockResolvedValue([
      {id:'reply',projectId:'p',parentId:'root',createdAt:earlier,body:'  Great\n project!  ',user:person,project:{title},parent:{userId:'viewer'}},
      {id:'comment',projectId:'p',createdAt:earlier,body:'How does the sensor work?',user:person,project:{title},parent:null},
    ]);
    const {items}=await service.activity('viewer');
    const reply=items.find(row=>row.kind==='PROJECT_REPLY');
    const comment=items.find(row=>row.kind==='PROJECT_COMMENT');
    expect(reply?.preview).toMatch(/^Great project! · Echo Vision/);
    expect(comment?.preview).toMatch(/^How does the sensor work\? · Echo Vision/);
    expect(Array.from(reply?.preview ?? '').length).toBeLessThanOrEqual(120);
    expect(reply?.projectId).toBe('p');
    expect(reply?.commentId).toBe('reply');
    expect(reply?.parentCommentId).toBe('root');
  });
  it('reads only a visible event and only the requested version',async()=>{
    const {service,prisma}=fixture();
    await expect(service.read('viewer','foreign',now.toISOString())).rejects.toThrow('Activity not found');
    await expect(service.read('viewer','decision:decision',earlier.toISOString())).rejects.toThrow('Activity not found');
    expect(prisma.activityReceipt.upsert).not.toHaveBeenCalled();
    await service.read('viewer','decision:decision',now.toISOString());
    expect(prisma.activityReceipt.upsert).toHaveBeenCalledWith({
      where:{userId_eventKey:{userId:'viewer',eventKey:'decision:decision'}},
      create:{userId:'viewer',eventKey:'decision:decision',readAt:now},update:{},
    });
  });
  it('does not make a newer event read using an old receipt',async()=>{
    const {service,prisma}=fixture();
    prisma.activityReceipt.findMany.mockResolvedValue([{eventKey:'decision:decision',readAt:earlier},{eventKey:'project-like:p:peer',readAt:earlier}]);
    const result=await service.activity('viewer');
    expect(result.items.map(row=>row.unread)).toEqual([true,false]);
    expect(result.unread).toBe(1);
  });
});
