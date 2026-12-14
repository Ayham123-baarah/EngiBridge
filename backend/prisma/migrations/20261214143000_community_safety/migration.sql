BEGIN;
ALTER TABLE "CommunityPost" ADD COLUMN "hiddenAt" TIMESTAMP(3);
ALTER TABLE "CommunityComment" ADD COLUMN "hiddenAt" TIMESTAMP(3);
CREATE TABLE "CommunityBlock" (
 "blockerId" UUID NOT NULL REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
 "blockedId" UUID NOT NULL REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
 "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
 PRIMARY KEY ("blockerId","blockedId"), CHECK ("blockerId" <> "blockedId")
);
CREATE INDEX "CommunityBlock_blockedId_idx" ON "CommunityBlock"("blockedId");
CREATE TABLE "CommunityReport" (
 "id" UUID NOT NULL PRIMARY KEY, "reporterId" UUID NOT NULL REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
 "targetKind" VARCHAR(12) NOT NULL, "targetId" UUID NOT NULL, "reason" VARCHAR(40) NOT NULL,
 "detail" VARCHAR(500) NOT NULL DEFAULT '', "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
 "resolvedAt" TIMESTAMP(3), "resolvedBy" UUID, "resolution" VARCHAR(20)
);
CREATE UNIQUE INDEX "CommunityReport_reporterId_targetKind_targetId_key" ON "CommunityReport"("reporterId","targetKind","targetId");
CREATE INDEX "CommunityReport_resolvedAt_createdAt_idx" ON "CommunityReport"("resolvedAt","createdAt");
CREATE INDEX "CommunityReport_targetKind_targetId_idx" ON "CommunityReport"("targetKind","targetId");
COMMIT;
