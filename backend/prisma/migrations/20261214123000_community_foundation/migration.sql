-- Additive community foundation; preserve all existing data.
BEGIN;
CREATE TYPE "CommunityPostType" AS ENUM ('GENERAL','QUESTION','DISCUSSION','PROJECT_UPDATE','EDUCATIONAL','OPPORTUNITY','TEAMMATES');
CREATE TYPE "CommunityReactionType" AS ENUM ('LIKE','HELPFUL','INSPIRING','SAVE');
CREATE TABLE "CommunityPost" (
 "id" UUID NOT NULL PRIMARY KEY, "authorId" UUID NOT NULL REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
 "type" "CommunityPostType" NOT NULL DEFAULT 'GENERAL', "body" VARCHAR(4000) NOT NULL,
 "tags" TEXT[] DEFAULT ARRAY[]::TEXT[], "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP, "updatedAt" TIMESTAMP(3) NOT NULL
);
CREATE INDEX "CommunityPost_createdAt_id_idx" ON "CommunityPost"("createdAt","id");
CREATE INDEX "CommunityPost_authorId_createdAt_idx" ON "CommunityPost"("authorId","createdAt");
CREATE INDEX "CommunityPost_type_createdAt_idx" ON "CommunityPost"("type","createdAt");
CREATE TABLE "CommunityComment" (
 "id" UUID NOT NULL PRIMARY KEY, "postId" UUID NOT NULL REFERENCES "CommunityPost"("id") ON DELETE CASCADE ON UPDATE CASCADE,
 "authorId" UUID NOT NULL REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
 "body" VARCHAR(2000) NOT NULL, "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX "CommunityComment_postId_createdAt_id_idx" ON "CommunityComment"("postId","createdAt","id");
CREATE INDEX "CommunityComment_authorId_idx" ON "CommunityComment"("authorId");
CREATE TABLE "CommunityReaction" (
 "postId" UUID NOT NULL REFERENCES "CommunityPost"("id") ON DELETE CASCADE ON UPDATE CASCADE,
 "userId" UUID NOT NULL REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
 "type" "CommunityReactionType" NOT NULL, "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
 PRIMARY KEY ("postId","userId","type")
);
CREATE INDEX "CommunityReaction_userId_type_createdAt_idx" ON "CommunityReaction"("userId","type","createdAt");
CREATE INDEX "CommunityReaction_postId_type_idx" ON "CommunityReaction"("postId","type");
COMMIT;
