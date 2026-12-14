-- Persistent lifecycle notifications are written in the same transaction as the
-- originating mutation. Interaction notifications are derived from live rows.
ALTER TABLE "ProjectMember" ADD COLUMN "endedByOwner" BOOLEAN NOT NULL DEFAULT false;
CREATE TABLE "PlatformNotification" (
  "id" UUID NOT NULL, "recipientId" UUID NOT NULL, "kind" VARCHAR(40) NOT NULL,
  "targetId" UUID, "preview" VARCHAR(500) NOT NULL DEFAULT '', "actorId" UUID,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CONSTRAINT "PlatformNotification_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "PlatformNotification_recipientId_fkey" FOREIGN KEY ("recipientId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE
);
CREATE INDEX "PlatformNotification_recipientId_createdAt_idx" ON "PlatformNotification"("recipientId","createdAt");
CREATE TABLE "ActivityReceipt" (
  "userId" UUID NOT NULL, "eventKey" VARCHAR(180) NOT NULL, "readAt" TIMESTAMP(3) NOT NULL,
  CONSTRAINT "ActivityReceipt_pkey" PRIMARY KEY ("userId","eventKey"),
  CONSTRAINT "ActivityReceipt_userId_fkey" FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE
);

CREATE FUNCTION engi_activity_ping(recipient UUID) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF recipient IS NOT NULL THEN PERFORM pg_notify('engi_activity',recipient::text); END IF;
END $$;

CREATE FUNCTION engi_notify(recipient UUID, event_kind TEXT, target UUID, snippet TEXT, who UUID DEFAULT NULL)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  IF recipient IS NULL OR recipient = who THEN RETURN; END IF;
  INSERT INTO "PlatformNotification" ("id","recipientId","kind","targetId","preview","actorId")
  SELECT gen_random_uuid(), recipient, event_kind, target, left(coalesce(snippet,''),500), who
  WHERE EXISTS (SELECT 1 FROM "User" WHERE id=recipient);
  PERFORM engi_activity_ping(recipient);
END $$;

CREATE FUNCTION engi_project_decision() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE k TEXT;
BEGIN
  IF NEW.status = OLD.status THEN RETURN NEW; END IF;
  IF NEW.status = 'APPROVED' THEN
    k := CASE WHEN OLD."rejectionReason" = 'Unpublished after a content report review.' THEN 'PROJECT_RESTORED' ELSE 'PROJECT_APPROVED' END;
  ELSIF NEW.status = 'REJECTED' THEN
    k := CASE WHEN NEW."rejectionReason" = 'Unpublished after a content report review.' THEN 'PROJECT_HIDDEN' ELSE 'PROJECT_REJECTED' END;
  ELSE RETURN NEW; END IF;
  PERFORM engi_notify(NEW."ownerId",k,NEW.id,NEW.title);
  RETURN NEW;
END $$;
CREATE TRIGGER engi_project_decision_trigger AFTER UPDATE OF status ON "Project"
FOR EACH ROW EXECUTE FUNCTION engi_project_decision();

CREATE FUNCTION engi_listing_decision() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.status <> OLD.status AND NEW.status IN ('APPROVED','REJECTED') THEN
    PERFORM engi_notify(NEW."sellerId",CASE WHEN NEW.status='APPROVED' THEN 'LISTING_APPROVED' ELSE 'LISTING_REJECTED' END,NEW.id,NEW.title);
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER engi_listing_decision_trigger AFTER UPDATE OF status ON "MarketplaceListing"
FOR EACH ROW EXECUTE FUNCTION engi_listing_decision();

CREATE FUNCTION engi_team_decision() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE p RECORD;
BEGIN
  IF TG_OP='DELETE' THEN
    PERFORM engi_activity_ping(OLD."userId"); RETURN OLD;
  END IF;
  IF NEW."userId" IS NULL THEN RETURN NEW; END IF;
  IF TG_OP='INSERT' THEN
    IF NEW.status='PENDING' THEN PERFORM engi_activity_ping(NEW."userId"); END IF;
    RETURN NEW;
  END IF;
  IF NEW.status=OLD.status THEN RETURN NEW; END IF;
  SELECT id,title,"ownerId" INTO p FROM "Project" WHERE id=NEW."projectId";
  IF NOT FOUND THEN RETURN NEW; END IF;
  PERFORM engi_activity_ping(NEW."userId");
  IF OLD.status='PENDING' AND NEW.status IN ('ACCEPTED','DECLINED') THEN
    PERFORM engi_notify(p."ownerId",CASE WHEN NEW.status='ACCEPTED' THEN 'TEAM_ACCEPTED' ELSE 'TEAM_DECLINED' END,p.id,p.title,NEW."userId");
  ELSIF OLD.status='ACCEPTED' AND NEW.status='DECLINED' THEN
    IF NEW."endedByOwner" THEN
      PERFORM engi_notify(NEW."userId",'TEAM_REMOVED',p.id,p.title,p."ownerId");
    ELSE
      PERFORM engi_notify(p."ownerId",'TEAM_LEFT',p.id,p.title,NEW."userId");
    END IF;
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER engi_team_decision_trigger AFTER INSERT OR UPDATE OR DELETE ON "ProjectMember"
FOR EACH ROW EXECUTE FUNCTION engi_team_decision();

CREATE FUNCTION engi_report_decision() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF OLD."resolvedAt" IS NULL AND NEW."resolvedAt" IS NOT NULL THEN
    IF TG_TABLE_NAME='ChatReport' THEN
      PERFORM engi_notify(NEW."reporterId",'CHAT_REPORT_RESOLVED',NULL,'');
    ELSE
      PERFORM engi_notify(NEW."reporterId",CASE WHEN NEW.resolution='HIDE' THEN 'REPORT_ACTIONED' ELSE 'REPORT_DISMISSED' END,NULL,'');
    END IF;
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER engi_report_decision_trigger AFTER UPDATE OF "resolvedAt" ON "CommunityReport"
FOR EACH ROW EXECUTE FUNCTION engi_report_decision();
CREATE TRIGGER engi_chat_report_decision_trigger AFTER UPDATE OF "resolvedAt" ON "ChatReport"
FOR EACH ROW EXECUTE FUNCTION engi_report_decision();

-- Send only a recipient ID to the API. PostgreSQL delivers NOTIFY after commit.
CREATE FUNCTION engi_project_social_ping() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE r RECORD; owner_id UUID; parent_owner UUID; project_id UUID; sender UUID;
BEGIN
  IF TG_OP='DELETE' THEN r:=OLD; ELSE r:=NEW; END IF;
  IF TG_TABLE_NAME='ProjectCommentLike' THEN
    SELECT "userId","projectId" INTO parent_owner,project_id FROM "ProjectComment" WHERE id=r."commentId";
    sender:=r."userId";
  ELSIF TG_TABLE_NAME='ProjectComment' THEN
    project_id:=r."projectId"; sender:=r."userId";
    SELECT "userId" INTO parent_owner FROM "ProjectComment" WHERE id=r."parentId";
    SELECT "ownerId" INTO owner_id FROM "Project" WHERE id=project_id;
  ELSE
    IF r.type <> 'LIKE' THEN RETURN r; END IF;
    project_id:=r."projectId"; sender:=r."userId";
    SELECT "ownerId" INTO owner_id FROM "Project" WHERE id=project_id;
  END IF;
  IF owner_id IS DISTINCT FROM sender THEN PERFORM engi_activity_ping(owner_id); END IF;
  IF TG_TABLE_NAME <> 'ProjectCommentLike' THEN
    PERFORM engi_activity_ping(m."userId") FROM "ProjectMember" m
      WHERE m."projectId"=project_id AND m.status='ACCEPTED' AND m."userId" IS DISTINCT FROM sender;
  END IF;
  IF parent_owner IS DISTINCT FROM sender AND parent_owner IS DISTINCT FROM owner_id THEN PERFORM engi_activity_ping(parent_owner); END IF;
  RETURN r;
END $$;
CREATE TRIGGER engi_project_reaction_ping AFTER INSERT OR DELETE ON "ProjectReaction"
FOR EACH ROW EXECUTE FUNCTION engi_project_social_ping();
CREATE TRIGGER engi_project_comment_ping AFTER INSERT OR UPDATE OF "hiddenAt" OR DELETE ON "ProjectComment"
FOR EACH ROW EXECUTE FUNCTION engi_project_social_ping();
CREATE TRIGGER engi_project_comment_like_ping AFTER INSERT OR DELETE ON "ProjectCommentLike"
FOR EACH ROW EXECUTE FUNCTION engi_project_social_ping();

CREATE FUNCTION engi_community_social_ping() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE r RECORD; recipient UUID; parent_owner UUID; sender UUID; body_text TEXT;
BEGIN
  IF TG_OP='DELETE' THEN r:=OLD; ELSE r:=NEW; END IF;
  IF TG_TABLE_NAME='CommunityFollow' THEN recipient:=r."followedId"; sender:=r."followerId";
  ELSIF TG_TABLE_NAME='CommunityReaction' THEN
    IF r.type <> 'LIKE' THEN RETURN r; END IF;
    SELECT "authorId" INTO recipient FROM "CommunityPost" WHERE id=r."postId"; sender:=r."userId";
  ELSIF TG_TABLE_NAME='CommunityCommentLike' THEN
    SELECT "authorId" INTO recipient FROM "CommunityComment" WHERE id=r."commentId"; sender:=r."userId";
  ELSIF TG_TABLE_NAME='CommunityComment' THEN
    SELECT "authorId" INTO recipient FROM "CommunityPost" WHERE id=r."postId";
    SELECT "authorId" INTO parent_owner FROM "CommunityComment" WHERE id=r."parentId";
    sender:=r."authorId"; body_text:=r.body;
  ELSE sender:=r."authorId"; body_text:=r.body;
  END IF;
  IF recipient IS DISTINCT FROM sender THEN PERFORM engi_activity_ping(recipient); END IF;
  IF parent_owner IS DISTINCT FROM sender AND parent_owner IS DISTINCT FROM recipient THEN PERFORM engi_activity_ping(parent_owner); END IF;
  IF body_text IS NOT NULL THEN
    PERFORM engi_activity_ping(u.id) FROM "User" u WHERE u.id<>sender AND lower(u.username) IN
      (SELECT lower(m[1]) FROM regexp_matches(body_text,'@([a-zA-Z0-9][a-zA-Z0-9._]{2,39})','g') m);
  END IF;
  RETURN r;
END $$;
CREATE TRIGGER engi_community_follow_ping AFTER INSERT OR DELETE ON "CommunityFollow" FOR EACH ROW EXECUTE FUNCTION engi_community_social_ping();
CREATE TRIGGER engi_community_reaction_ping AFTER INSERT OR DELETE ON "CommunityReaction" FOR EACH ROW EXECUTE FUNCTION engi_community_social_ping();
CREATE TRIGGER engi_community_comment_like_ping AFTER INSERT OR DELETE ON "CommunityCommentLike" FOR EACH ROW EXECUTE FUNCTION engi_community_social_ping();
CREATE TRIGGER engi_community_comment_ping AFTER INSERT OR UPDATE OF "hiddenAt" OR DELETE ON "CommunityComment" FOR EACH ROW EXECUTE FUNCTION engi_community_social_ping();
CREATE TRIGGER engi_community_post_ping AFTER INSERT OR UPDATE OF body,"hiddenAt" OR DELETE ON "CommunityPost" FOR EACH ROW EXECUTE FUNCTION engi_community_social_ping();

-- A moderation hide is distinguishable from the author's own deletion by
-- the report decision timestamp written in the same transaction.
CREATE FUNCTION engi_content_hidden_notice() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE recipient UUID; k TEXT;
BEGIN
  IF OLD."hiddenAt" IS NOT NULL OR NEW."hiddenAt" IS NULL THEN RETURN NEW; END IF;
  IF TG_TABLE_NAME='CommunityPost' THEN k:='POST'; recipient:=NEW."authorId";
  ELSIF TG_TABLE_NAME='CommunityComment' THEN k:='COMMENT'; recipient:=NEW."authorId";
  ELSE k:='PROJ_COMMENT'; recipient:=NEW."userId"; END IF;
  IF EXISTS (SELECT 1 FROM "CommunityReport" WHERE "targetKind"=k AND "targetId"=NEW.id
    AND resolution='HIDE' AND "resolvedAt"=NEW."hiddenAt") THEN
    PERFORM engi_notify(recipient,'CONTENT_HIDDEN',NULL,'');
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER engi_post_hidden_notice AFTER UPDATE OF "hiddenAt" ON "CommunityPost" FOR EACH ROW EXECUTE FUNCTION engi_content_hidden_notice();
CREATE TRIGGER engi_comment_hidden_notice AFTER UPDATE OF "hiddenAt" ON "CommunityComment" FOR EACH ROW EXECUTE FUNCTION engi_content_hidden_notice();
CREATE TRIGGER engi_project_comment_hidden_notice AFTER UPDATE OF "hiddenAt" ON "ProjectComment" FOR EACH ROW EXECUTE FUNCTION engi_content_hidden_notice();

-- Read-state changes invalidate other sessions of the same account.
CREATE FUNCTION engi_read_state_ping() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF TG_TABLE_NAME='User' THEN
    IF NEW."communityActivitySeenAt" IS DISTINCT FROM OLD."communityActivitySeenAt" THEN
      PERFORM engi_activity_ping(NEW.id);
    END IF;
  ELSE
    PERFORM engi_activity_ping(NEW."userId");
  END IF;
  RETURN NEW;
END $$;
CREATE TRIGGER engi_activity_receipt_ping AFTER INSERT OR UPDATE OF "readAt" ON "ActivityReceipt" FOR EACH ROW EXECUTE FUNCTION engi_read_state_ping();
CREATE TRIGGER engi_activity_watermark_ping AFTER UPDATE OF "communityActivitySeenAt" ON "User" FOR EACH ROW EXECUTE FUNCTION engi_read_state_ping();
