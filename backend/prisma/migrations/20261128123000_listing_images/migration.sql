ALTER TABLE "MarketplaceListing" ADD COLUMN "imageFiles" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[];
