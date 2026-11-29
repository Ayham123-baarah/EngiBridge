ALTER TABLE "MarketplaceListing" ADD COLUMN "specifications" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[];
