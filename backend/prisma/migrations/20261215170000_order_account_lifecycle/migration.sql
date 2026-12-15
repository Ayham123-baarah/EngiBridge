-- Preserve completed/cancelled order records independently of account deletion.
ALTER TABLE "MarketplaceOrder"
 DROP CONSTRAINT "MarketplaceOrder_listingId_fkey",
 DROP CONSTRAINT "MarketplaceOrder_buyerId_fkey",
 DROP CONSTRAINT "MarketplaceOrder_sellerId_fkey",
 DROP CONSTRAINT "MarketplaceOrder_participants_check",
 ALTER COLUMN "listingId" DROP NOT NULL,
 ALTER COLUMN "buyerId" DROP NOT NULL,
 ALTER COLUMN "sellerId" DROP NOT NULL;
ALTER TABLE "MarketplaceOrder"
 ADD CONSTRAINT "MarketplaceOrder_listingId_fkey" FOREIGN KEY ("listingId") REFERENCES "MarketplaceListing"("id") ON DELETE SET NULL ON UPDATE CASCADE,
 ADD CONSTRAINT "MarketplaceOrder_buyerId_fkey" FOREIGN KEY ("buyerId") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE,
 ADD CONSTRAINT "MarketplaceOrder_sellerId_fkey" FOREIGN KEY ("sellerId") REFERENCES "User"("id") ON DELETE SET NULL ON UPDATE CASCADE,
 ADD CONSTRAINT "MarketplaceOrder_participants_check" CHECK ("buyerId" IS NULL OR "sellerId" IS NULL OR "buyerId" <> "sellerId"),
 ADD CONSTRAINT "MarketplaceOrder_active_links_check" CHECK (status NOT IN ('PENDING','ACCEPTED') OR
 ("listingId" IS NOT NULL AND "buyerId" IS NOT NULL AND "sellerId" IS NOT NULL));
CREATE OR REPLACE FUNCTION engi_order_notice() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE recipient UUID; event_kind TEXT;
BEGIN
 IF TG_OP = 'INSERT' THEN
   event_kind := 'LISTING_ORDER_CREATED';
 ELSE
   IF NEW.status = OLD.status THEN RETURN NEW; END IF;
   event_kind := 'LISTING_ORDER_' || NEW.status::text;
 END IF;
 FOR recipient IN SELECT DISTINCT u FROM unnest(ARRAY[NEW."buyerId",NEW."sellerId"]) AS participants(u)
   WHERE u IS NOT NULL AND u IS DISTINCT FROM NEW."lastActorId"
 LOOP
   INSERT INTO "PlatformNotification" ("id","recipientId","kind","targetId","preview","actorId","createdAt")
   VALUES (gen_random_uuid(),recipient,event_kind,NEW.id,left(NEW.title,500),NEW."lastActorId",timezone('UTC',clock_timestamp()));
   PERFORM engi_activity_ping(recipient);
 END LOOP;
 RETURN NEW;
END $$;
