-- Repair marketplace order notifications without changing orders or stock.
-- Prisma DateTime values are interpreted as UTC. An explicit UTC timestamp
-- avoids session-local CURRENT_TIMESTAMP casts into timestamp without time zone.
CREATE OR REPLACE FUNCTION engi_order_notice() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE recipient UUID; event_kind TEXT;
BEGIN
  IF TG_OP = 'INSERT' THEN
    event_kind := 'LISTING_ORDER_CREATED';
  ELSE
    IF NEW.status = OLD.status THEN RETURN NEW; END IF;
    event_kind := 'LISTING_ORDER_' || NEW.status::text;
  END IF;
  recipient := CASE WHEN NEW."lastActorId" = NEW."buyerId" THEN NEW."sellerId" ELSE NEW."buyerId" END;
  INSERT INTO "PlatformNotification" ("id","recipientId","kind","targetId","preview","actorId","createdAt")
  VALUES (gen_random_uuid(),recipient,event_kind,NEW.id,left(NEW.title,500),NEW."lastActorId",
    timezone('UTC',clock_timestamp()));
  PERFORM engi_activity_ping(recipient);
  RETURN NEW;
END $$;

DROP TRIGGER IF EXISTS engi_order_notice_trigger ON "MarketplaceOrder";
CREATE TRIGGER engi_order_notice_trigger AFTER INSERT OR UPDATE OF status ON "MarketplaceOrder"
FOR EACH ROW EXECUTE FUNCTION engi_order_notice();

-- Repair only order notifications dated in the future. Known order timestamps
-- are preferred; unknown historical transition times are bounded by repair time.
UPDATE "PlatformNotification" n
SET "createdAt" = LEAST(
  CASE WHEN n.kind = 'LISTING_ORDER_CREATED' THEN o."createdAt"
       WHEN n.kind = 'LISTING_ORDER_' || o.status::text THEN o."updatedAt"
       ELSE timezone('UTC',clock_timestamp()) END,
  timezone('UTC',clock_timestamp()))
FROM "MarketplaceOrder" o
WHERE n."targetId" = o.id AND n.kind IN ('LISTING_ORDER_CREATED','LISTING_ORDER_ACCEPTED',
  'LISTING_ORDER_REJECTED','LISTING_ORDER_CANCELLED','LISTING_ORDER_COMPLETED')
AND n."createdAt" > timezone('UTC',clock_timestamp());

-- Recover missing creation notices and the current transition, if known.
-- Do not reconstruct intermediate transitions that cannot be proven.
INSERT INTO "PlatformNotification" ("id","recipientId","kind","targetId","preview","actorId","createdAt")
SELECT gen_random_uuid(),o."sellerId",'LISTING_ORDER_CREATED',o.id,left(o.title,500),o."buyerId",
  LEAST(o."createdAt",timezone('UTC',clock_timestamp()))
FROM "MarketplaceOrder" o
WHERE NOT EXISTS (
  SELECT 1 FROM "PlatformNotification" n WHERE n."targetId"=o.id
    AND n.kind='LISTING_ORDER_CREATED' AND n."recipientId"=o."sellerId"
);

INSERT INTO "PlatformNotification" ("id","recipientId","kind","targetId","preview","actorId","createdAt")
SELECT gen_random_uuid(),
  CASE WHEN o."lastActorId"=o."buyerId" THEN o."sellerId" ELSE o."buyerId" END,
  'LISTING_ORDER_' || o.status::text,o.id,left(o.title,500),o."lastActorId",
  LEAST(o."updatedAt",timezone('UTC',clock_timestamp()))
FROM "MarketplaceOrder" o
WHERE o.status <> 'PENDING' AND NOT EXISTS (
  SELECT 1 FROM "PlatformNotification" n WHERE n."targetId"=o.id
    AND n.kind='LISTING_ORDER_' || o.status::text
    AND n."recipientId"=CASE WHEN o."lastActorId"=o."buyerId" THEN o."sellerId" ELSE o."buyerId" END
);
