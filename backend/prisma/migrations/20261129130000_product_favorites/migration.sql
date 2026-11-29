CREATE TABLE "CatalogFavorite" (
    "userId" UUID NOT NULL,
    "componentId" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "CatalogFavorite_pkey" PRIMARY KEY ("userId", "componentId")
);
CREATE TABLE "ListingFavorite" (
    "userId" UUID NOT NULL,
    "listingId" UUID NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "ListingFavorite_pkey" PRIMARY KEY ("userId", "listingId")
);
CREATE INDEX "CatalogFavorite_componentId_idx" ON "CatalogFavorite"("componentId");
CREATE INDEX "ListingFavorite_listingId_idx" ON "ListingFavorite"("listingId");
ALTER TABLE "CatalogFavorite" ADD CONSTRAINT "CatalogFavorite_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "CatalogFavorite" ADD CONSTRAINT "CatalogFavorite_componentId_fkey" FOREIGN KEY ("componentId") REFERENCES "CatalogComponent"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "ListingFavorite" ADD CONSTRAINT "ListingFavorite_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "ListingFavorite" ADD CONSTRAINT "ListingFavorite_listingId_fkey" FOREIGN KEY ("listingId") REFERENCES "MarketplaceListing"("id") ON DELETE CASCADE ON UPDATE CASCADE;
