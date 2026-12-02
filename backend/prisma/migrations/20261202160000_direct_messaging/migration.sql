-- Preserve the earlier migration checksum. No messaging API has been shipped.
-- Stop rather than discard any manually inserted or unexpected legacy conversations.
BEGIN;
LOCK TABLE "Conversation", "Message" IN ACCESS EXCLUSIVE MODE;
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM "Conversation") OR EXISTS (SELECT 1 FROM "Message") THEN
    RAISE EXCEPTION 'Legacy messaging data exists; back up and migrate it explicitly before converting to direct messaging';
  END IF;
END $$;

ALTER TABLE "Conversation" DROP CONSTRAINT "Conversation_listingId_fkey";
ALTER TABLE "Conversation" DROP CONSTRAINT "Conversation_distinct_participants";
DROP INDEX "Conversation_listingId_buyerId_key";
ALTER TABLE "Conversation" DROP COLUMN "listingId";
ALTER TABLE "Conversation" RENAME COLUMN "buyerId" TO "participantOneId";
ALTER TABLE "Conversation" RENAME COLUMN "sellerId" TO "participantTwoId";
ALTER TABLE "Conversation" RENAME CONSTRAINT "Conversation_buyerId_fkey" TO "Conversation_participantOneId_fkey";
ALTER TABLE "Conversation" RENAME CONSTRAINT "Conversation_sellerId_fkey" TO "Conversation_participantTwoId_fkey";
ALTER INDEX "Conversation_buyerId_updatedAt_id_idx" RENAME TO "Conversation_participantOneId_updatedAt_id_idx";
ALTER INDEX "Conversation_sellerId_updatedAt_id_idx" RENAME TO "Conversation_participantTwoId_updatedAt_id_idx";
ALTER TABLE "Conversation" ADD CONSTRAINT "Conversation_canonical_pair" CHECK ("participantOneId" < "participantTwoId");
CREATE UNIQUE INDEX "Conversation_participantOneId_participantTwoId_key" ON "Conversation"("participantOneId", "participantTwoId");

CREATE TYPE "MessageType" AS ENUM ('TEXT', 'LISTING');
ALTER TABLE "Message" ADD COLUMN "type" "MessageType" NOT NULL DEFAULT 'TEXT';
ALTER TABLE "Message" ADD COLUMN "listingId" UUID;
ALTER TABLE "Message" ALTER COLUMN "body" SET DEFAULT '';
ALTER TABLE "Message" DROP CONSTRAINT "Message_nonblank_body";
-- LISTING may have a null reference after deletion; the send API must require a valid listing on creation.
ALTER TABLE "Message" ADD CONSTRAINT "Message_valid_payload" CHECK (
  ("type" = 'TEXT' AND "listingId" IS NULL AND "body" ~ '[^[:space:]]')
  OR "type" = 'LISTING'
);
CREATE INDEX "Message_listingId_idx" ON "Message"("listingId");
ALTER TABLE "Message" ADD CONSTRAINT "Message_listingId_fkey" FOREIGN KEY ("listingId") REFERENCES "MarketplaceListing"("id") ON DELETE SET NULL ON UPDATE CASCADE;
COMMIT;
