ALTER TABLE "ProjectComment" ADD COLUMN "parentId" UUID;
ALTER TABLE "ProjectComment" ADD CONSTRAINT "ProjectComment_parentId_fkey" FOREIGN KEY ("parentId") REFERENCES "ProjectComment"("id") ON DELETE CASCADE ON UPDATE CASCADE;
CREATE INDEX "ProjectComment_projectId_parentId_hiddenAt_createdAt_id_idx" ON "ProjectComment"("projectId", "parentId", "hiddenAt", "createdAt", "id");
