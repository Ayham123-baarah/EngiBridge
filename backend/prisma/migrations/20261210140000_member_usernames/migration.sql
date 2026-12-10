-- Preserve existing IDs, accounts and all project memberships.
ALTER TABLE "User" ADD COLUMN "username" VARCHAR(40);
UPDATE "User" SET "username" = COALESCE(NULLIF(left(regexp_replace(lower("name"), '[^a-z0-9]+', '', 'g'), 7), ''), 'member') || '_' || replace("id"::text, '-', '');
ALTER TABLE "User" ALTER COLUMN "username" SET NOT NULL;
ALTER TABLE "User" ALTER COLUMN "username" SET DEFAULT ('member_'::text || replace((gen_random_uuid())::text, '-'::text, ''::text));
CREATE UNIQUE INDEX "User_username_key" ON "User"("username");
ALTER TABLE "User" ADD CONSTRAINT "User_username_format" CHECK ("username" ~ '^[a-z0-9][a-z0-9._]{2,39}$');
