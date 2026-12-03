# Direct messaging — phase 1

Scope: private one-to-one conversations independent of marketplace listings. The schema, conversation open/read, text send/history, inbox, unread count and read receipts REST endpoints are implemented; listing sharing is implemented; UI is not available yet. Project sharing and group chats are outside this phase.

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

## Implemented endpoints (phase 2b)
- POST /messaging/conversations/:id/messages { clientMessageId: UUID, body: string } returns HTTP 200 with the persisted text message. The sender is derived from JWT; both participants must remain active and verified. The service serializes sends with account locks, saves message and updates conversation atomically. Same sender/conversation/client ID and normalized body returns the original record, while a different body yields 409. Retries do not change conversation updatedAt.
- GET /messaging/conversations/:id/messages?limit=30&before=UUID returns { messages, hasMore, nextCursor }. Newest-first, deterministic by createdAt then id; limit 1–100, default 30. Pass nextCursor as before for older messages. Cursor must belong to this conversation. History does not mark messages read automatically. No nonparticipant access.
- Only TEXT is accepted for now. Listing sharing will extend this API after visibility and deletion behavior are tested. No new migration needed.

## Implemented endpoints (phase 2c)
- GET /messaging/conversations?limit=30&before=UUID returns { conversations, hasMore, nextCursor }. Only the caller's nonempty conversations appear; newest activity first, then ID. Each entry includes lastMessage and unreadCount. Empty conversations are hidden for both participants until the first send. Live activity may reorder inbox pages; refresh from the first page and deduplicate by ID.
- GET /messaging/conversations/unread-count returns { unreadCount } for all incoming unread messages across the caller's conversations, not only the current page.
- POST /messaging/conversations/:id/read { messageIds: UUID[] } returns { updatedCount }. Accepts 1–100 distinct IDs; only incoming, unread messages belonging to the selected conversation are updated. Foreign, already read and own IDs do not change anything. Explicit acknowledgements never mark new unseen messages read, never change conversation updatedAt and are safe to retry. History fetch remains read-only.
- All use the existing JWT guard and no-store responses. Suspended counterparts do not prevent reading old history. No new migration needed. Realtime updates are still pending.

## Implemented endpoints (phase 2d)
- POST /messaging/conversations/:id/share-listing { clientMessageId: UUID, listingId: UUID, body?: string } returns a LISTING message. Body is an optional caption; no other fields can be supplied. Membership, eligibility, atomic send and deduplication use the same path as text. A listing must be approved, available and have an active verified seller at first send. The sender need not own the listing and the recipient need not be the seller.
- LISTING responses (send, history, inbox preview) include listing: { id, title, priceIls: decimal string, imageUrl: public relative path or null } or listing: null if currently unavailable. No private image URLs or raw hidden listing IDs. Cards resolve current data in a bounded batch per page; previously cached client data must be refreshed. TEXT response shape is unchanged.
- A retry with identical payload returns the existing row even if a listing becomes unavailable; after hard deletion the FK becomes null and a retry of the old listing ID returns 409, not a duplicate. A separate text send still works. No migration needed.
- Privacy rule for card reads is intentionally stricter than the current marketplace feed (active verified seller required). User-entered captions remain as authored, even if the listing becomes unavailable.

## Flutter integration (phase 3a)
- lib/models/messaging.dart parses typed participants, conversations, messages, shared cards and paginated responses.
- MessagingRepository wraps all eight authenticated endpoints without caching private messages. Generate a UUID once per logical send with newClientMessageId and retain it on retry. History arrives newest-first. The UI must merge pages by ID and acknowledge only messages actually displayed.
- Shared image paths must be public API paths for the referenced listing. Missing or hidden cards render as unavailable.
- AuthSession discards responses from previous session generations, including stale 401 responses. Screens must also clear their state on account change.
- E2E files now run sequentially by default; individual concurrency tests still issue concurrent HTTP requests. No migration or additional dependency.

## Flutter UI (phase 3b)
- Messages destination in MainShell, responsive split inbox/chat, member profile Send message entry point, text send with in-memory retry key, page loading, explicit mark-loaded-read and manual refresh. Search filters loaded conversations only. Pending draft is local to the selected pane; navigating away discards it.
- Shared listing title/price/unavailable placeholder is rendered; product navigation, share picker, global unread badge, realtime and account blocking remain pending. No migration needed.

## Member discovery
Authenticated verified members can search by name at GET /messaging/conversations/recipients?q=... (1–80 nonblank characters, max 20 results). Self, suspended and unverified accounts are excluded. Only ID, name and public avatar path are returned. No email or phone search. The New Message dialog searches automatically after 350 ms of inactivity, or immediately on explicit submission; empty conversations remain outside the inbox until a message is sent. Rate limiting and blocking remain future work.

## Automatic refresh (polling)
While Messages is mounted, the current route is visible and the app is resumed, the inbox and open history refresh every four seconds. No overlapping requests per pane; silent errors preserve existing content, manual refresh remains available. An in-flight history refresh is discarded if a send/read mutation starts. History retains a contiguous older tail when the latest page overlaps, otherwise it resets to a contiguous page. History polling pauses while scrolling away from the newest messages; inbox polling pauses above 100 loaded conversations to avoid unbounded queries. Timers are cancelled on disposal. This is polling, not WebSocket realtime.

## Read and composer behavior
Incoming messages are automatically acknowledged by explicit IDs when at least half of their bubble (or half the viewport for oversized bubbles) intersects the chat viewport, the app is resumed and the route is current. The manual mark-loaded-read action remains available. Acknowledgement is a UI visibility signal, not proof of human reading. Desktop plain Enter sends, Shift+Enter retains multiline editing, and composition/modifier keys are not intercepted. No backend change.

## Global unread badge
MainShell owns a session-scoped UnreadMessagesCounter, using the existing unread-count endpoint every four seconds while resumed. Desktop sidebar and compact navigation listen to the count without rebuilding the active feature. Successful conversation mutations request an immediate refresh; overlapping requests are coalesced and failures keep the last confirmed count. Counts are cleared with shell disposal on account changes. Zero hides the badge and values above 99 display 99+. No backend or schema change.

## Realtime and safety bundle
- Authenticated WebSocket /messaging/socket (ws server, web_socket_channel client). JWT is the first frame, never a URL parameter. Origin restriction, bounded connections/payloads/frame rate, heartbeat, current account/verification/token-version rechecks, reconnect with backoff. Socket signals invalidate REST data; no message bodies travel over the socket. Existing four-second polling remains a fallback/reconciliation path. Single-server in-memory presence; online means an authenticated connected session, not necessarily a human looking at the screen. Typing sends no text and expires after four seconds. Presence and typing are pair-scoped and disabled when blocked.
- Marketplace sharing picker returns 30 currently public available cards, with title/price/image and optional caption. Retry preserves message ID. The existing share API rechecks availability and history redacts unavailable cards.
- Notifications are in-app only: newest 50 unread incoming message events derived from stored messages; clicking opens the chat, visible read acknowledgement clears notifications. Generic toast on incoming socket event outside Messages. No push, email or durable notification history yet.
- Conversation block uses two independent persistent flags. Either flag stops new text/listing sends in both directions; only the flag owner can clear it. Existing history and acknowledgements remain available. Block is messaging-only, not a site-wide marketplace visibility block. User-row locking serializes block/send. Reports store a user-selected reason and optional explanation, one report per reporter/conversation, duplicate submits return the original report. ADMIN/OWNER review queue (oldest 50 unresolved), resolve records reviewer and time; does not suspend automatically or expose private chat history. Reports cascade when conversation is deleted, so retention policy requires review before launch.
- Installation requires regenerating dependency lockfiles (npm install and flutter pub get), Prisma generate and deploying the new chat safety migration to both main and disposable test DB. Production deployment requires WSS/TLS, proxy upgrade support, explicit origins, rate limits and distributed presence/pubsub before horizontal scaling.

## Workspace polish
Notifications stay inside MainShell, with All/Unread filters over the latest 50 incoming messages and readAt retained from messages. Badge counts all unread messages (not limited to the 50-item view). Read notifications remain until displaced by newer messages or deletion. Chat reports live in the administration workspace. Shared listing cards open current marketplace details by listing ID, never stored private listing data. Blocked chat hides the composer, preserving drafts and history; only the blocker sees the quick unblock button. Presence dot and animated typing use server events. No new database migration.

Visible but unfocused browser/desktop windows (inactive lifecycle) refresh chat data, notification lists and unread badges. Automatic read acknowledgement and outgoing typing signals still require a resumed/focused window; focusing a chat rechecks visible unread bubbles. Hidden/paused windows do not poll.
