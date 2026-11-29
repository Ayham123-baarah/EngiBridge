# Product favorites

Private JWT-protected GET /favorites returns saved references (kind, id, createdAt), newest first. PUT /favorites accepts {kind: "catalog" | "listing", id, saved: boolean}. Idempotent insert/delete. User ID always comes from JWT, not the request body. Only existing catalog products and approved available listings may be saved. Two FK-backed join tables prevent collisions and cascade on deletion. References to listings temporarily hidden or sold remain private; public data must be resolved from the existing approved feed, not from a private listing query. No prices or personal seller details are copied into favorites.

Migration is additive. Do not reset local data.
