# Direct messaging — phase 1

Scope: private one-to-one conversations independent of marketplace listings. The schema and conversation open/read REST endpoints are implemented; message sending and UI are not available yet. Project sharing and group chats are outside this phase.

## Data model
- Conversation: one pair of distinct users. Normalize UUID strings to lowercase and sort them in lexicographic order (equivalent to PostgreSQL UUID order for canonical UUID strings). Store the smaller ID first. The SQL CHECK and unique index enforce this even for concurrent starts.
- Message: TEXT or LISTING, optional listingId, optional caption for listing shares, text up to 2,000 characters, sender, timestamps and recipient read marker. A stable client-generated UUID identifies a logical send across retries.
- TEXT requires nonblank text and no listing reference. LISTING must reference a currently public approved available listing at send time; a null reference later denotes a deleted listing. No snapshot of private listing metadata is stored. At read time resolve current visibility; render unavailable for missing or non-public listings without leaking hidden metadata. A listing share does not grant access to restricted listing data.
- Future PROJECT sharing can add a typed optional foreign key once the project model exists. No generic unvalidated polymorphic IDs.
- Indexes support inbox ordering, history pagination by (createdAt, id) and unread counts. Update Conversation.updatedAt transactionally on send.
- The SQL migration includes CHECK constraints not expressed in Prisma schema; preserve them in future migrations.
- Migration 15 preserves migration 14's checksum and refuses to convert nonempty legacy messaging tables rather than silently lose history. No previous messaging endpoints have been shipped.

## Proposed service rules (not yet implemented)
- Reuse JwtAuthGuard. Only active, verified participants can access their own conversations. Admin and Owner are not exempt. Derive sender from authentication; check membership on every request.
- Start a conversation with another active verified user; never with oneself. Return the existing canonical pair on duplicate or concurrent starts. Do not auto-send a listing just by opening a conversation.
- Selling, archiving, rejecting or deleting a listing never deletes or closes direct conversations. Only public approved available listing cards can be shared; old cards become unavailable when not public.
- Retain history for active verified participants if the other account is suspended; block sends while either is ineligible. Recheck relevant account state transactionally.
- Keep existing hard-delete policy for now: deleting either participant cascades the conversation and all its messages, including the other participant's copy. This policy must be reviewed before public release; dialog already discloses it. Deleting an unrelated shared listing sets Message.listingId to null and preserves the conversation.
- Only recipients acknowledge incoming messages. ReadAt records client acknowledgement, not proof of human attention.
- Reuse clientMessageId across retries; reject a reused key with different payload. Validate, persist and commit before realtime events.
- Anti-abuse: implement send/start rate limits and blocking before public release; report/mute/archive/privacy controls are future features. No unbounded user search or disclosure of private email addresses.
- Implement authenticated REST first, then Flutter UI and realtime delivery. Never trust a room ID as authorization. Text is not end-to-end encrypted; avoid logging message contents and use HTTPS/WSS in deployment.

## Implemented endpoints (phase 2a)
- POST /messaging/conversations { recipientId: UUID } returns HTTP 200 with the existing or newly created conversation. Actor comes from JWT. Both accounts are locked in canonical order and checked for eligibility; opening an existing conversation does not change its updatedAt. An unavailable recipient produces 404.
- GET /messaging/conversations/:id returns HTTP 200 only for a participant, or 404 otherwise. Both endpoints use JwtAuthGuard and private, no-store responses.
- Response: id, createdAt, updatedAt, participantOne and participantTwo (each id and name only). No private email or password fields.
- Empty conversations may be created by opening a chat; the future inbox should not show empty incoming chats. Add rate limits and blocking before enabling unrestricted messaging publicly.
