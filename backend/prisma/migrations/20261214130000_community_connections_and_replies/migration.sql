BEGIN;
CREATE TABLE "CommunityFollow" (
  "followerId" UUID NOT NULL REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  "followedId" UUID NOT NULL REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "CommunityFollow_pkey" PRIMARY KEY ("followerId","followedId"),
  CONSTRAINT "CommunityFollow_not_self" CHECK ("followerId" <> "followedId")
);
CREATE INDEX "CommunityFollow_followedId_createdAt_idx" ON "CommunityFollow"("followedId","createdAt");
ALTER TABLE "CommunityComment" ADD COLUMN "parentId" UUID;
ALTER TABLE "CommunityComment" ADD CONSTRAINT "CommunityComment_parentId_fkey" FOREIGN KEY ("parentId") REFERENCES "CommunityComment"("id") ON DELETE SET NULL ON UPDATE CASCADE;
CREATE INDEX "CommunityComment_parentId_idx" ON "CommunityComment"("parentId");
ALTER TABLE "CommunityPost" ADD COLUMN "acceptedCommentId" UUID;
CREATE UNIQUE INDEX "CommunityPost_acceptedCommentId_key" ON "CommunityPost"("acceptedCommentId");
ALTER TABLE "CommunityPost" ADD CONSTRAINT "CommunityPost_acceptedCommentId_fkey" FOREIGN KEY ("acceptedCommentId") REFERENCES "CommunityComment"("id") ON DELETE SET NULL ON UPDATE CASCADE;
COMMIT;
