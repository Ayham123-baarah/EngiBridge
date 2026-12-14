BEGIN;
ALTER TABLE "CommunityPost" ADD COLUMN "repostOfId" UUID;
ALTER TABLE "CommunityPost" ADD CONSTRAINT "CommunityPost_repostOfId_fkey" FOREIGN KEY ("repostOfId") REFERENCES "CommunityPost"("id") ON DELETE CASCADE ON UPDATE CASCADE;
CREATE UNIQUE INDEX "CommunityPost_authorId_repostOfId_key" ON "CommunityPost"("authorId","repostOfId");
CREATE INDEX "CommunityPost_repostOfId_idx" ON "CommunityPost"("repostOfId");
COMMIT;
