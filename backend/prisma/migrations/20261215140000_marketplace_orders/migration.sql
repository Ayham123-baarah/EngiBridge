CREATE TYPE "MarketplaceOrderStatus" AS ENUM ('PENDING','ACCEPTED','REJECTED','CANCELLED','COMPLETED');

CREATE TABLE "MarketplaceOrder" (
  "id" UUID NOT NULL,
  "listingId" UUID NOT NULL,
  "buyerId" UUID NOT NULL,
  "sellerId" UUID NOT NULL,
  "title" TEXT NOT NULL,
  "quantity" INTEGER NOT NULL,
  "unitPriceIls" DECIMAL(12,2) NOT NULL,
  "totalPriceIls" DECIMAL(16,2) NOT NULL,
  "status" "MarketplaceOrderStatus" NOT NULL DEFAULT 'PENDING',
  "lastActorId" UUID NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "MarketplaceOrder_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "MarketplaceOrder_listingId_fkey" FOREIGN KEY ("listingId") REFERENCES "MarketplaceListing"("id") ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT "MarketplaceOrder_buyerId_fkey" FOREIGN KEY ("buyerId") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT "MarketplaceOrder_sellerId_fkey" FOREIGN KEY ("sellerId") REFERENCES "User"("id") ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT "MarketplaceOrder_quantity_check" CHECK ("quantity" BETWEEN 1 AND 10000),
  CONSTRAINT "MarketplaceOrder_price_check" CHECK ("unitPriceIls" > 0 AND "totalPriceIls" = "unitPriceIls" * "quantity"),
  CONSTRAINT "MarketplaceOrder_participants_check" CHECK ("buyerId" <> "sellerId" AND "lastActorId" IN ("buyerId","sellerId"))
);
CREATE INDEX "MarketplaceOrder_buyerId_createdAt_idx" ON "MarketplaceOrder"("buyerId","createdAt");
CREATE INDEX "MarketplaceOrder_sellerId_createdAt_idx" ON "MarketplaceOrder"("sellerId","createdAt");
CREATE INDEX "MarketplaceOrder_listingId_status_idx" ON "MarketplaceOrder"("listingId","status");

CREATE FUNCTION engi_order_notice() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE recipient UUID; event_kind TEXT;
BEGIN
  IF TG_OP = 'INSERT' THEN
    event_kind := 'LISTING_ORDER_CREATED';
  ELSE
    IF NEW.status = OLD.status THEN RETURN NEW; END IF;
    event_kind := 'LISTING_ORDER_' || NEW.status::text;
  END IF;
  recipient := CASE WHEN NEW."lastActorId" = NEW."buyerId" THEN NEW."sellerId" ELSE NEW."buyerId" END;
  PERFORM engi_notify(recipient, event_kind, NEW.id, NEW.title, NEW."lastActorId");
  RETURN NEW;
END $$;
CREATE TRIGGER engi_order_notice_trigger AFTER INSERT OR UPDATE OF status ON "MarketplaceOrder"
FOR EACH ROW EXECUTE FUNCTION engi_order_notice();
