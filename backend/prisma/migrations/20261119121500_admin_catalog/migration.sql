-- Extend existing accounts without removing users.
CREATE TYPE "AccountStatus" AS ENUM ('ACTIVE', 'SUSPENDED');
ALTER TABLE "User" ADD COLUMN "status" "AccountStatus" NOT NULL DEFAULT 'ACTIVE';
ALTER TABLE "User" ADD COLUMN "tokenVersion" INTEGER NOT NULL DEFAULT 0;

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

-- Student sale listings are kept separate from supplier catalog records.
CREATE TYPE "ListingStatus" AS ENUM ('PENDING', 'APPROVED', 'REJECTED');
CREATE TABLE "MarketplaceListing" (
  "id" UUID NOT NULL,
  "sellerId" UUID NOT NULL,
  "title" TEXT NOT NULL,
  "description" TEXT NOT NULL,
  "priceIls" DECIMAL(12,2) NOT NULL,
  "quantityAvailable" INTEGER NOT NULL,
  "itemCondition" TEXT NOT NULL,
  "status" "ListingStatus" NOT NULL DEFAULT 'PENDING',
  "rejectionReason" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "MarketplaceListing_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "MarketplaceListing_sellerId_fkey" FOREIGN KEY ("sellerId")
    REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE
);
CREATE INDEX "MarketplaceListing_sellerId_createdAt_idx" ON "MarketplaceListing"("sellerId", "createdAt");
CREATE INDEX "MarketplaceListing_status_createdAt_idx" ON "MarketplaceListing"("status", "createdAt");
