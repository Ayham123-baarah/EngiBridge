-- Additive hardware project foundation; no existing rows or tables are changed.
BEGIN;

CREATE TYPE "ProjectType" AS ENUM ('GRADUATION', 'COURSE', 'PERSONAL');
CREATE TYPE "ProjectStatus" AS ENUM ('DRAFT', 'PENDING', 'APPROVED', 'REJECTED');
CREATE TYPE "ProjectMemberStatus" AS ENUM ('PENDING', 'ACCEPTED', 'DECLINED', 'EXTERNAL');
CREATE TYPE "ProjectMediaType" AS ENUM ('IMAGE', 'VIDEO', 'YOUTUBE');
CREATE TYPE "ProjectResourceType" AS ENUM ('PDF', 'SOURCE_CODE', 'CIRCUIT_DIAGRAM', 'PCB_DESIGN', 'LINK');
CREATE TYPE "ProjectReactionType" AS ENUM ('LIKE', 'SAVE');

CREATE TABLE "ProjectCategory" (
  "id" SERIAL NOT NULL,
  "name" VARCHAR(100) NOT NULL,
  "sortOrder" INTEGER NOT NULL DEFAULT 0,
  "active" BOOLEAN NOT NULL DEFAULT true,
  CONSTRAINT "ProjectCategory_pkey" PRIMARY KEY ("id")
);
CREATE UNIQUE INDEX "ProjectCategory_name_key" ON "ProjectCategory"("name");

CREATE TABLE "Project" (
  "id" UUID NOT NULL,
  "ownerId" UUID NOT NULL,
  "categoryId" INTEGER NOT NULL,
  "title" VARCHAR(160) NOT NULL,
  "shortDescription" VARCHAR(300) NOT NULL DEFAULT '',
  "description" TEXT NOT NULL DEFAULT '',
  "problem" TEXT NOT NULL DEFAULT '',
  "solution" TEXT NOT NULL DEFAULT '',
  "university" VARCHAR(120) NOT NULL DEFAULT '',
  "type" "ProjectType" NOT NULL,
  "technologies" TEXT[] DEFAULT ARRAY[]::TEXT[],
  "processor" VARCHAR(120) NOT NULL DEFAULT '',
  "estimatedBuildCostIls" DECIMAL(12,2),
  "status" "ProjectStatus" NOT NULL DEFAULT 'DRAFT',
  "rejectionReason" VARCHAR(500),
  "revision" INTEGER NOT NULL DEFAULT 0,
  "publishedAt" TIMESTAMP(3),
  "archivedAt" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "Project_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "Project_nonblank_title" CHECK ("title" ~ '[^[:space:]]'),
  CONSTRAINT "Project_revision_nonnegative" CHECK ("revision" >= 0),
  CONSTRAINT "Project_cost_nonnegative" CHECK ("estimatedBuildCostIls" >= 0)
);
CREATE INDEX "Project_ownerId_createdAt_idx" ON "Project"("ownerId", "createdAt");
CREATE INDEX "Project_status_archivedAt_publishedAt_id_idx" ON "Project"("status", "archivedAt", "publishedAt", "id");
CREATE INDEX "Project_categoryId_status_idx" ON "Project"("categoryId", "status");

CREATE TABLE "ProjectMember" (
  "id" UUID NOT NULL,
  "projectId" UUID NOT NULL,
  "userId" UUID,
  "externalName" VARCHAR(120),
  "role" VARCHAR(100) NOT NULL DEFAULT '',
  "status" "ProjectMemberStatus" NOT NULL DEFAULT 'PENDING',
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "respondedAt" TIMESTAMP(3),
  CONSTRAINT "ProjectMember_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "ProjectMember_identity" CHECK (("userId" IS NOT NULL AND "externalName" IS NULL AND "status" <> 'EXTERNAL') OR ("userId" IS NULL AND "externalName" IS NOT NULL AND "externalName" ~ '[^[:space:]]' AND "status" = 'EXTERNAL'))
);
CREATE UNIQUE INDEX "ProjectMember_projectId_userId_key" ON "ProjectMember"("projectId", "userId");
CREATE INDEX "ProjectMember_userId_status_idx" ON "ProjectMember"("userId", "status");

CREATE TABLE "ProjectMedia" (
  "id" UUID NOT NULL,
  "projectId" UUID NOT NULL,
  "type" "ProjectMediaType" NOT NULL,
  "storageKey" VARCHAR(255),
  "externalUrl" VARCHAR(2048),
  "sortOrder" INTEGER NOT NULL DEFAULT 0,
  "isCover" BOOLEAN NOT NULL DEFAULT false,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "ProjectMedia_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "ProjectMedia_source" CHECK (("type" = 'YOUTUBE' AND "externalUrl" IS NOT NULL AND "storageKey" IS NULL) OR ("type" IN ('IMAGE', 'VIDEO') AND "storageKey" IS NOT NULL AND "externalUrl" IS NULL)),
  CONSTRAINT "ProjectMedia_cover_image" CHECK (NOT "isCover" OR "type" = 'IMAGE'),
  CONSTRAINT "ProjectMedia_sort_nonnegative" CHECK ("sortOrder" >= 0)
);
CREATE INDEX "ProjectMedia_projectId_sortOrder_idx" ON "ProjectMedia"("projectId", "sortOrder");

CREATE TABLE "ProjectResource" (
  "id" UUID NOT NULL,
  "projectId" UUID NOT NULL,
  "type" "ProjectResourceType" NOT NULL,
  "title" VARCHAR(160) NOT NULL,
  "storageKey" VARCHAR(255),
  "externalUrl" VARCHAR(2048),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "ProjectResource_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "ProjectResource_source" CHECK (("storageKey" IS NULL) <> ("externalUrl" IS NULL)),
  CONSTRAINT "ProjectResource_link_external" CHECK ("type" <> 'LINK' OR "externalUrl" IS NOT NULL),
  CONSTRAINT "ProjectResource_nonblank_title" CHECK ("title" ~ '[^[:space:]]')
);
CREATE INDEX "ProjectResource_projectId_idx" ON "ProjectResource"("projectId");

CREATE TABLE "ProjectComponent" (
  "id" UUID NOT NULL,
  "projectId" UUID NOT NULL,
  "catalogComponentId" TEXT,
  "marketplaceListingId" UUID,
  "componentName" VARCHAR(160) NOT NULL,
  "quantity" INTEGER NOT NULL DEFAULT 1,
  "notes" VARCHAR(500) NOT NULL DEFAULT '',
  "sortOrder" INTEGER NOT NULL DEFAULT 0,
  CONSTRAINT "ProjectComponent_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "ProjectComponent_quantity_positive" CHECK ("quantity" > 0),
  CONSTRAINT "ProjectComponent_name_nonblank" CHECK ("componentName" ~ '[^[:space:]]'),
  CONSTRAINT "ProjectComponent_sort_nonnegative" CHECK ("sortOrder" >= 0)
);
CREATE INDEX "ProjectComponent_projectId_sortOrder_idx" ON "ProjectComponent"("projectId", "sortOrder");
CREATE INDEX "ProjectComponent_catalogComponentId_idx" ON "ProjectComponent"("catalogComponentId");
CREATE INDEX "ProjectComponent_marketplaceListingId_idx" ON "ProjectComponent"("marketplaceListingId");

CREATE TABLE "ProjectReaction" (
  "projectId" UUID NOT NULL,
  "userId" UUID NOT NULL,
  "type" "ProjectReactionType" NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "ProjectReaction_pkey" PRIMARY KEY ("projectId", "userId", "type")
);
CREATE INDEX "ProjectReaction_userId_type_createdAt_idx" ON "ProjectReaction"("userId", "type", "createdAt");
CREATE INDEX "ProjectReaction_projectId_type_idx" ON "ProjectReaction"("projectId", "type");

CREATE TABLE "ProjectComment" (
  "id" UUID NOT NULL,
  "projectId" UUID NOT NULL,
  "userId" UUID NOT NULL,
  "body" VARCHAR(2000) NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  "hiddenAt" TIMESTAMP(3),
  CONSTRAINT "ProjectComment_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "ProjectComment_body_nonblank" CHECK ("body" ~ '[^[:space:]]')
);
CREATE INDEX "ProjectComment_projectId_hiddenAt_createdAt_id_idx" ON "ProjectComment"("projectId", "hiddenAt", "createdAt", "id");
CREATE INDEX "ProjectComment_userId_idx" ON "ProjectComment"("userId");
ALTER TABLE "Project" ADD CONSTRAINT "Project_ownerId_fkey" FOREIGN KEY ("ownerId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "Project" ADD CONSTRAINT "Project_categoryId_fkey" FOREIGN KEY ("categoryId") REFERENCES "ProjectCategory"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "ProjectMember" ADD CONSTRAINT "ProjectMember_projectId_fkey" FOREIGN KEY ("projectId") REFERENCES "Project"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "ProjectMember" ADD CONSTRAINT "ProjectMember_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "ProjectMedia" ADD CONSTRAINT "ProjectMedia_projectId_fkey" FOREIGN KEY ("projectId") REFERENCES "Project"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "ProjectResource" ADD CONSTRAINT "ProjectResource_projectId_fkey" FOREIGN KEY ("projectId") REFERENCES "Project"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "ProjectComponent" ADD CONSTRAINT "ProjectComponent_projectId_fkey" FOREIGN KEY ("projectId") REFERENCES "Project"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "ProjectComponent" ADD CONSTRAINT "ProjectComponent_catalogComponentId_fkey" FOREIGN KEY ("catalogComponentId") REFERENCES "CatalogComponent"("id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "ProjectComponent" ADD CONSTRAINT "ProjectComponent_marketplaceListingId_fkey" FOREIGN KEY ("marketplaceListingId") REFERENCES "MarketplaceListing"("id") ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE "ProjectReaction" ADD CONSTRAINT "ProjectReaction_projectId_fkey" FOREIGN KEY ("projectId") REFERENCES "Project"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "ProjectReaction" ADD CONSTRAINT "ProjectReaction_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "ProjectComment" ADD CONSTRAINT "ProjectComment_projectId_fkey" FOREIGN KEY ("projectId") REFERENCES "Project"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "ProjectComment" ADD CONSTRAINT "ProjectComment_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- Only one cover image per project. Publication checks (at least one image and component) belong in the service.
CREATE UNIQUE INDEX "ProjectMedia_one_cover_per_project" ON "ProjectMedia"("projectId") WHERE "isCover" = true;

INSERT INTO "ProjectCategory" ("name", "sortOrder") VALUES
  ('Embedded Systems', 10),
  ('Robotics & Automation', 20),
  ('IoT', 30),
  ('Digital Design & FPGA', 40),
  ('Electronics & PCB', 50),
  ('Electrical & Power Systems', 60),
  ('Mechanical & Mechatronics', 70),
  ('Biomedical Hardware', 80),
  ('AI with Hardware', 90),
  ('Other Hardware', 100);

COMMIT;
