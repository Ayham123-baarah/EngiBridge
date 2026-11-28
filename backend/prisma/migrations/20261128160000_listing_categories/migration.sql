ALTER TABLE "MarketplaceListing" ADD COLUMN "categoryId" INTEGER, ADD COLUMN "subcategoryId" INTEGER;
CREATE INDEX "MarketplaceListing_categoryId_idx" ON "MarketplaceListing"("categoryId");
CREATE INDEX "MarketplaceListing_subcategoryId_idx" ON "MarketplaceListing"("subcategoryId");
ALTER TABLE "MarketplaceListing" ADD CONSTRAINT "MarketplaceListing_categoryId_fkey" FOREIGN KEY ("categoryId") REFERENCES "CatalogCategory"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
ALTER TABLE "MarketplaceListing" ADD CONSTRAINT "MarketplaceListing_subcategoryId_fkey" FOREIGN KEY ("subcategoryId") REFERENCES "CatalogSubcategory"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
