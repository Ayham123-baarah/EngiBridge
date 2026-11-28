CREATE TYPE "ListingAvailability" AS ENUM ('AVAILABLE', 'SOLD', 'ARCHIVED');
ALTER TABLE "MarketplaceListing" ADD COLUMN "availability" "ListingAvailability" NOT NULL DEFAULT 'AVAILABLE',
ADD COLUMN "revision" INTEGER NOT NULL DEFAULT 0;
DROP INDEX "MarketplaceListing_status_createdAt_idx";
CREATE INDEX "MarketplaceListing_status_availability_createdAt_idx" ON "MarketplaceListing"("status", "availability", "createdAt");
