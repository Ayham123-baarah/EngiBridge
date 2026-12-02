ALTER TABLE "Conversation" ADD COLUMN "blockedByOne" BOOLEAN NOT NULL DEFAULT false,
ADD COLUMN "blockedByTwo" BOOLEAN NOT NULL DEFAULT false;
CREATE TABLE "ChatReport" (
  "id" UUID NOT NULL,
  "conversationId" UUID NOT NULL,
  "reporterId" UUID NOT NULL,
  "reportedId" UUID NOT NULL,
  "reason" VARCHAR(40) NOT NULL,
  "detail" VARCHAR(500) NOT NULL DEFAULT '',
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "resolvedAt" TIMESTAMP(3),
  "resolvedBy" UUID,
  CONSTRAINT "ChatReport_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "ChatReport_conversationId_fkey" FOREIGN KEY ("conversationId") REFERENCES "Conversation"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  CONSTRAINT "ChatReport_distinct_users" CHECK ("reporterId" <> "reportedId")
);
CREATE UNIQUE INDEX "ChatReport_conversationId_reporterId_key" ON "ChatReport"("conversationId","reporterId");
CREATE INDEX "ChatReport_resolvedAt_createdAt_idx" ON "ChatReport"("resolvedAt","createdAt");
