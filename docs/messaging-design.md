# Marketplace messaging — phase 1

Scope: one-to-one text conversations tied to marketplace listings, not catalog components. This commit introduces only the schema; no API or UI is available yet.

## Data model
- Conversation: one per listing and buyer, with seller derived from the listing. The database rejects duplicate pairs and self-conversations.
- Message: text up to 2,000 characters, sender, timestamps and recipient read marker. A client-generated UUID identifies a logical message across retries. Server assigns its own ID.
- Indexes support inbox ordering, history pagination by (createdAt, id), and unread count. The future service must update Conversation.updatedAt in the same transaction when sending a message.
- The SQL migration includes CHECK constraints not expressed in Prisma schema. Preserve them when reviewing future migrations.

## Proposed service rules (not yet implemented)
- Use the existing JwtAuthGuard; only active, verified participants can access their own conversations. Admin and Owner are not exempt.
- Derive sender and buyer from authentication, seller from the listing. Check membership on every read, send, and read-marker request. The foreign keys alone do not enforce sender membership or seller identity.
- New conversation only for approved, available listings from an active, verified seller, not one's own listing.
- Existing history remains available to active, verified participants when a listing is sold, archived, pending or rejected. Existing conversations can send for approved AVAILABLE or SOLD listings; archive or moderation prevents new messages until eligible. A suspended/unverified counterpart prevents sending. Recheck these rules transactionally.
- A hard deletion of either participant or the listing cascades the entire conversation and its messages, including the other participant's copies. This is a proposed privacy policy and is not equivalent to retention for dispute resolution. Ordinary archival does not delete history. The account deletion dialog discloses this behavior.
- ReadAt belongs to the recipient; only the other participant can mark an incoming message read. Read means an explicit client acknowledgement, not proof of human attention.
- Retry idempotency: reuse clientMessageId for the same send; reject a reused key with a different body. Validate, persist and commit before publishing realtime events.
- Implement authenticated REST first, then realtime transport, then Flutter UI and notifications. Never use a client-supplied room ID as authorization. History stays in PostgreSQL, not in sockets.
- Text is not end-to-end encrypted. Do not log message contents; use HTTPS/WSS in deployment.
