CREATE TABLE "ProjectCommentLike" (
  "commentId" UUID NOT NULL,
  "userId" UUID NOT NULL,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "ProjectCommentLike_pkey" PRIMARY KEY ("commentId", "userId")
);
CREATE INDEX "ProjectCommentLike_userId_idx" ON "ProjectCommentLike"("userId");
ALTER TABLE "ProjectCommentLike" ADD CONSTRAINT "ProjectCommentLike_commentId_fkey" FOREIGN KEY ("commentId") REFERENCES "ProjectComment"("id") ON DELETE CASCADE ON UPDATE CASCADE;
ALTER TABLE "ProjectCommentLike" ADD CONSTRAINT "ProjectCommentLike_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
