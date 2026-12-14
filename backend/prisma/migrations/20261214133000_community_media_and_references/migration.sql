BEGIN;
ALTER TABLE "CommunityPost" ADD COLUMN "referenceKind" VARCHAR(16), ADD COLUMN "referenceId" VARCHAR(128);
CREATE TABLE "CommunityAttachment" (
 "id" UUID NOT NULL PRIMARY KEY,
 "postId" UUID NOT NULL REFERENCES "CommunityPost"("id") ON DELETE CASCADE ON UPDATE CASCADE,
 "filename" VARCHAR(150) NOT NULL, "mime" VARCHAR(80) NOT NULL,
 "size" INTEGER NOT NULL, "bytes" BYTEA NOT NULL,
 "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX "CommunityAttachment_postId_createdAt_idx" ON "CommunityAttachment"("postId","createdAt");
COMMIT;
