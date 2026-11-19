-- Extend existing accounts without removing users.
CREATE TYPE "AccountStatus" AS ENUM ('ACTIVE', 'SUSPENDED');
ALTER TABLE "User" ADD COLUMN "status" "AccountStatus" NOT NULL DEFAULT 'ACTIVE';

-- Catalog models are independent from the legacy Supabase database.
CREATE TABLE "CatalogCategory" (
  "id" SERIAL NOT NULL,
  "name" TEXT NOT NULL,
  "sortOrder" INTEGER NOT NULL DEFAULT 0,
  CONSTRAINT "CatalogCategory_pkey" PRIMARY KEY ("id")
);
CREATE TABLE "CatalogSubcategory" (
  "id" SERIAL NOT NULL,
  "categoryId" INTEGER NOT NULL,
  "name" TEXT NOT NULL,
  CONSTRAINT "CatalogSubcategory_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "CatalogSubcategory_categoryId_fkey" FOREIGN KEY ("categoryId")
    REFERENCES "CatalogCategory"("id") ON DELETE RESTRICT ON UPDATE CASCADE
);
CREATE TABLE "CatalogComponent" (
  "id" TEXT NOT NULL,
  "name" TEXT NOT NULL,
  "categoryId" INTEGER,
  "subcategoryId" INTEGER,
  "priceNis" DECIMAL(12,2),
  "imageUrl" TEXT,
  "description" TEXT NOT NULL DEFAULT '',
  "supplierName" TEXT NOT NULL DEFAULT '',
  "supplierProductUrl" TEXT,
  "featured" BOOLEAN NOT NULL DEFAULT false,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "CatalogComponent_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "CatalogComponent_categoryId_fkey" FOREIGN KEY ("categoryId")
    REFERENCES "CatalogCategory"("id") ON DELETE SET NULL ON UPDATE CASCADE,
  CONSTRAINT "CatalogComponent_subcategoryId_fkey" FOREIGN KEY ("subcategoryId")
    REFERENCES "CatalogSubcategory"("id") ON DELETE SET NULL ON UPDATE CASCADE
);
CREATE UNIQUE INDEX "CatalogCategory_name_key" ON "CatalogCategory"("name");
CREATE UNIQUE INDEX "CatalogSubcategory_categoryId_name_key"
  ON "CatalogSubcategory"("categoryId", "name");
CREATE INDEX "CatalogComponent_categoryId_idx" ON "CatalogComponent"("categoryId");
CREATE INDEX "CatalogComponent_subcategoryId_idx" ON "CatalogComponent"("subcategoryId");
