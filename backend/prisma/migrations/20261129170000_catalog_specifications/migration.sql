ALTER TABLE "CatalogComponent" ADD COLUMN "specifications" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
ADD COLUMN "datasheetUrl" TEXT;
