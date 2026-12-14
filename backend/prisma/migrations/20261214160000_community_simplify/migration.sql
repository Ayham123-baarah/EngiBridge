BEGIN;
-- Preserve legacy reaction rows; project their positive intent onto one Like per user.
INSERT INTO "CommunityReaction" ("postId","userId","type","createdAt")
SELECT "postId","userId",'LIKE'::"CommunityReactionType",MIN("createdAt")
FROM "CommunityReaction" WHERE "type" IN ('HELPFUL','INSPIRING')
GROUP BY "postId","userId"
ON CONFLICT ("postId","userId","type") DO NOTHING;
CREATE TABLE "CommunityCommentLike" (
 "commentId" UUID NOT NULL REFERENCES "CommunityComment"("id") ON DELETE CASCADE ON UPDATE CASCADE,
 "userId" UUID NOT NULL REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE,
 "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
 PRIMARY KEY ("commentId","userId")
);
CREATE INDEX "CommunityCommentLike_userId_idx" ON "CommunityCommentLike"("userId");
COMMIT;
