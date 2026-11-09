-- EngiBridge app-wide RBAC and Marketplace moderation.
-- Depends on profiles and marketplace_listings foundations. NOT yet deployed.
-- The original marketplace_admins proposal must NOT be deployed alongside this.
-- Owner bootstrap is an operator-only separate SQL action, never by display name.

CREATE TABLE public.user_roles (
  user_id uuid PRIMARY KEY REFERENCES public.profiles(id) ON DELETE RESTRICT,
  role text NOT NULL CHECK (role IN ('owner', 'admin')),
  assigned_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  assigned_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX user_roles_one_owner ON public.user_roles(role)
  WHERE role = 'owner';

CREATE TABLE public.permissions (
  permission_code text PRIMARY KEY,
  description text NOT NULL
);
INSERT INTO public.permissions(permission_code, description) VALUES
 ('marketplace.review','Read pending student listings'),
 ('marketplace.approve','Approve pending student listings'),
 ('marketplace.reject','Reject pending student listings'),
 ('projects.review','Read submitted engineering projects'),
 ('projects.approve','Approve pending engineering projects'),
 ('projects.reject','Reject pending engineering projects'),
 ('catalog.create','Create supplier catalog items (future feature)'),
 ('catalog.update','Update supplier catalog items (future feature)'),
 ('catalog.disable','Disable supplier catalog items (future feature)'),
 ('reports.review','Read submitted reports (future feature)'),
 ('reports.resolve','Resolve reports (future feature)');

CREATE TABLE public.admin_permissions (
  user_id uuid NOT NULL REFERENCES public.user_roles(user_id) ON DELETE CASCADE,
  permission_code text NOT NULL REFERENCES public.permissions(permission_code) ON DELETE RESTRICT,
  granted_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  granted_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id,permission_code)
);
CREATE TABLE public.admin_audit_log (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  actor_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  target_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
  action text NOT NULL CHECK (action IN ('admin_added','admin_removed','permission_granted','permission_revoked')),
  permission_code text,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX admin_audit_target_idx ON public.admin_audit_log(target_id,created_at DESC);

ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_permissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_audit_log ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON TABLE public.user_roles,public.permissions,
  public.admin_permissions,public.admin_audit_log FROM PUBLIC,anon,authenticated;
GRANT SELECT ON TABLE public.user_roles,public.permissions,
  public.admin_permissions,public.admin_audit_log TO authenticated;

-- PostgreSQL must own this SECURITY DEFINER function; deploy from a trusted
-- Supabase migration role. The empty search_path prevents object shadowing.
CREATE FUNCTION public.engi_is_owner()
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_roles
    WHERE user_id = (SELECT auth.uid()) AND role = 'owner'
  )
$$;
CREATE FUNCTION public.engi_has_permission(p_permission text)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.user_roles r
    WHERE r.user_id = (SELECT auth.uid())
      AND (
        r.role = 'owner'
        OR (
          r.role = 'admin' AND EXISTS (
            SELECT 1 FROM public.admin_permissions ap
            WHERE ap.user_id = r.user_id
              AND ap.permission_code = p_permission
          )
        )
      )
  )
$$;
REVOKE ALL ON FUNCTION public.engi_is_owner() FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.engi_has_permission(text) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.engi_is_owner() TO authenticated;
GRANT EXECUTE ON FUNCTION public.engi_has_permission(text) TO authenticated;

CREATE POLICY "Role owner or self can read role" ON public.user_roles
 FOR SELECT TO authenticated
 USING (user_id = (SELECT auth.uid()) OR (SELECT public.engi_is_owner()));
CREATE POLICY "Signed-in users can see permission definitions" ON public.permissions
 FOR SELECT TO authenticated USING (true);
CREATE POLICY "Role owner or self can read permissions" ON public.admin_permissions
 FOR SELECT TO authenticated
 USING (user_id = (SELECT auth.uid()) OR (SELECT public.engi_is_owner()));
CREATE POLICY "Only owner can read admin audit" ON public.admin_audit_log
 FOR SELECT TO authenticated USING ((SELECT public.engi_is_owner()));

-- Owner-only admin assignment. The application client cannot write tables.
-- The owner role is never modified by application RPCs.
CREATE FUNCTION public.engi_set_admin(p_user_id uuid,p_enabled boolean)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_role text;
BEGIN
 IF NOT public.engi_is_owner() THEN
   RAISE EXCEPTION 'Owner only' USING ERRCODE='42501';
 END IF;
 IF p_user_id IS NULL OR p_enabled IS NULL OR p_user_id = auth.uid() THEN
   RAISE EXCEPTION 'Invalid admin target' USING ERRCODE='22023';
 END IF;
 PERFORM 1 FROM public.profiles WHERE id=p_user_id FOR UPDATE;
 IF NOT FOUND THEN
   RAISE EXCEPTION 'Profile not found' USING ERRCODE='P0002';
 END IF;
 SELECT role INTO v_role FROM public.user_roles WHERE user_id=p_user_id FOR UPDATE;
 IF v_role = 'owner' THEN
   RAISE EXCEPTION 'Owner role cannot be changed' USING ERRCODE='42501';
 END IF;
 IF p_enabled AND v_role IS NULL THEN
   INSERT INTO public.user_roles(user_id,role,assigned_by)
   VALUES(p_user_id,'admin',auth.uid());
   INSERT INTO public.admin_audit_log(actor_id,target_id,action)
   VALUES(auth.uid(),p_user_id,'admin_added');
 ELSIF NOT p_enabled AND v_role='admin' THEN
   DELETE FROM public.user_roles WHERE user_id=p_user_id;
   INSERT INTO public.admin_audit_log(actor_id,target_id,action)
   VALUES(auth.uid(),p_user_id,'admin_removed');
 END IF;
END;
$$;

CREATE FUNCTION public.engi_set_admin_permission(
 p_user_id uuid,p_permission_code text,p_enabled boolean
)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE v_role text;
BEGIN
 IF NOT public.engi_is_owner() THEN
   RAISE EXCEPTION 'Owner only' USING ERRCODE='42501';
 END IF;
 IF p_user_id IS NULL OR p_permission_code IS NULL OR p_enabled IS NULL THEN
   RAISE EXCEPTION 'Invalid permission change' USING ERRCODE='22023';
 END IF;
 IF NOT EXISTS(SELECT 1 FROM public.permissions WHERE permission_code=p_permission_code) THEN
   RAISE EXCEPTION 'Unknown permission' USING ERRCODE='22023';
 END IF;
 SELECT role INTO v_role FROM public.user_roles WHERE user_id=p_user_id FOR UPDATE;
 IF v_role IS DISTINCT FROM 'admin' THEN
   RAISE EXCEPTION 'Target must be an admin' USING ERRCODE='22023';
 END IF;
 IF p_enabled THEN
   INSERT INTO public.admin_permissions(user_id,permission_code,granted_by)
     VALUES(p_user_id,p_permission_code,auth.uid()) ON CONFLICT DO NOTHING;
   IF FOUND THEN
     INSERT INTO public.admin_audit_log(actor_id,target_id,action,permission_code)
     VALUES(auth.uid(),p_user_id,'permission_granted',p_permission_code);
   END IF;
 ELSE
   DELETE FROM public.admin_permissions
   WHERE user_id=p_user_id AND permission_code=p_permission_code;
   IF FOUND THEN
     INSERT INTO public.admin_audit_log(actor_id,target_id,action,permission_code)
     VALUES(auth.uid(),p_user_id,'permission_revoked',p_permission_code);
   END IF;
 END IF;
END;
$$;
REVOKE ALL ON FUNCTION public.engi_set_admin(uuid,boolean) FROM PUBLIC,anon,authenticated;
REVOKE ALL ON FUNCTION public.engi_set_admin_permission(uuid,text,boolean) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.engi_set_admin(uuid,boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION public.engi_set_admin_permission(uuid,text,boolean) TO authenticated;

-- Owner can view basic account profiles to select admins; normal users retain
-- their existing self-only profile visibility.
CREATE POLICY "Owner can browse account profiles"
 ON public.profiles FOR SELECT TO authenticated
 USING ((SELECT public.engi_is_owner()));

-- Marketplace status is server-managed. Review permission is distinct from
-- approval/rejection, and neither grants owner/admin assignment capabilities.
ALTER TABLE public.marketplace_listings
 ADD COLUMN rejection_reason text
 CHECK (rejection_reason IS NULL OR char_length(rejection_reason)<=1000);
-- Existing marketplace clients have column-scoped SELECT privileges. Grant
-- just this new seller-facing field so rejected sellers can read their reason.
-- Existing row RLS still prevents unrelated users seeing rejected listings.
GRANT SELECT(rejection_reason) ON public.marketplace_listings TO authenticated;
CREATE POLICY "Marketplace reviewers can inspect all listings"
 ON public.marketplace_listings FOR SELECT TO authenticated
 USING (
  (SELECT public.engi_has_permission('marketplace.review'))
  OR (status = 'pending' AND (
    (SELECT public.engi_has_permission('marketplace.approve'))
    OR (SELECT public.engi_has_permission('marketplace.reject'))
  ))
 );

CREATE TABLE public.marketplace_moderation_events (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 listing_id uuid NOT NULL REFERENCES public.marketplace_listings(id) ON DELETE RESTRICT,
 moderator_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
 from_status text NOT NULL,
 to_status text NOT NULL CHECK(to_status IN ('approved','rejected')),
 review_note text,
 reviewed_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX marketplace_moderation_events_listing_idx
 ON public.marketplace_moderation_events(listing_id,reviewed_at DESC);
ALTER TABLE public.marketplace_moderation_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON TABLE public.marketplace_moderation_events FROM PUBLIC,anon,authenticated;
GRANT SELECT ON TABLE public.marketplace_moderation_events TO authenticated;
CREATE POLICY "Marketplace reviewers can read moderation history"
 ON public.marketplace_moderation_events FOR SELECT TO authenticated
 USING ((SELECT public.engi_has_permission('marketplace.review')));

CREATE FUNCTION public.engi_moderate_marketplace_listing(
 p_listing_id uuid,p_decision text,p_review_note text DEFAULT NULL
)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $$
DECLARE
 v_prior_status text;
 v_moderator uuid := auth.uid();
 v_note text := NULLIF(btrim(COALESCE(p_review_note,'')),'');
 v_permission text;
BEGIN
 IF p_decision NOT IN ('approved','rejected') OR p_decision IS NULL THEN
   RAISE EXCEPTION 'Invalid moderation decision' USING ERRCODE='22023';
 END IF;
 v_permission := CASE WHEN p_decision='approved'
   THEN 'marketplace.approve' ELSE 'marketplace.reject' END;
 IF v_moderator IS NULL OR NOT public.engi_has_permission(v_permission) THEN
   RAISE EXCEPTION 'Not permitted to moderate this decision' USING ERRCODE='42501';
 END IF;
 IF v_note IS NOT NULL AND char_length(v_note)>1000 THEN
   RAISE EXCEPTION 'Review note too long' USING ERRCODE='22023';
 END IF;
 IF p_decision='rejected' AND (v_note IS NULL OR char_length(v_note)<5) THEN
   RAISE EXCEPTION 'Rejection requires at least five characters'
   USING ERRCODE='22023';
 END IF;
 SELECT status INTO v_prior_status
 FROM public.marketplace_listings WHERE id=p_listing_id FOR UPDATE;
 IF NOT FOUND THEN
   RAISE EXCEPTION 'Listing not found' USING ERRCODE='P0002';
 END IF;
 IF v_prior_status<>'pending' THEN
   RAISE EXCEPTION 'Only pending listings can be reviewed' USING ERRCODE='22023';
 END IF;
 UPDATE public.marketplace_listings SET
   status=p_decision,
   rejection_reason=CASE WHEN p_decision='rejected' THEN v_note ELSE NULL END
 WHERE id=p_listing_id;
 INSERT INTO public.marketplace_moderation_events(
   listing_id,moderator_id,from_status,to_status,review_note)
 VALUES(p_listing_id,v_moderator,v_prior_status,p_decision,v_note);
END;
$$;
REVOKE ALL ON FUNCTION public.engi_moderate_marketplace_listing(uuid,text,text)
 FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.engi_moderate_marketplace_listing(uuid,text,text)
 TO authenticated;

-- Projects are separate user submissions, with independent moderation.
CREATE TABLE public.project_submissions (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 author_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
 title text NOT NULL CHECK(char_length(btrim(title)) BETWEEN 5 AND 160),
 description text NOT NULL CHECK(char_length(btrim(description)) BETWEEN 20 AND 8000),
 technologies text CHECK(technologies IS NULL OR char_length(technologies)<=500),
 repository_url text CHECK(repository_url IS NULL OR
   (char_length(repository_url)<=1000 AND repository_url ~ '^https://[^[:space:]/?#]+')),
 status text NOT NULL DEFAULT 'pending'
   CHECK(status IN ('pending','approved','rejected')),
 rejection_reason text CHECK(rejection_reason IS NULL OR char_length(rejection_reason)<=1000),
 created_at timestamptz NOT NULL DEFAULT now(),
 updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX project_submissions_author_idx
 ON public.project_submissions(author_id,created_at DESC);
CREATE INDEX project_submissions_pending_idx
 ON public.project_submissions(created_at) WHERE status='pending';
ALTER TABLE public.project_submissions ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.project_submissions FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.project_submissions TO authenticated;
GRANT INSERT(author_id,title,description,technologies,repository_url)
 ON public.project_submissions TO authenticated;
CREATE POLICY "Students can submit own pending projects"
 ON public.project_submissions FOR INSERT TO authenticated
 WITH CHECK(author_id=(SELECT auth.uid()) AND status='pending');
CREATE POLICY "Approved and own projects and delegated reviewers"
 ON public.project_submissions FOR SELECT TO authenticated
 USING(status='approved' OR author_id=(SELECT auth.uid())
   OR (SELECT public.engi_has_permission('projects.review'))
   OR (status='pending' AND (
      (SELECT public.engi_has_permission('projects.approve'))
      OR (SELECT public.engi_has_permission('projects.reject'))
   )));

CREATE TABLE public.project_moderation_events (
 id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
 project_id uuid NOT NULL REFERENCES public.project_submissions(id) ON DELETE RESTRICT,
 moderator_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
 from_status text NOT NULL,
 to_status text NOT NULL CHECK(to_status IN ('approved','rejected')),
 review_note text,
 reviewed_at timestamptz NOT NULL DEFAULT now()
);
ALTER TABLE public.project_moderation_events ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.project_moderation_events FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.project_moderation_events TO authenticated;
CREATE POLICY "Project reviewers can read review history"
 ON public.project_moderation_events FOR SELECT TO authenticated
 USING ((SELECT public.engi_has_permission('projects.review')));

CREATE FUNCTION public.engi_moderate_project(
 p_project_id uuid,p_decision text,p_review_note text DEFAULT NULL
)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=''
AS $$
DECLARE
 v_prior text;
 v_note text := NULLIF(btrim(COALESCE(p_review_note,'')),'');
 v_permission text;
BEGIN
 IF p_decision IS NULL OR p_decision NOT IN ('approved','rejected') THEN
   RAISE EXCEPTION 'Invalid project decision' USING ERRCODE='22023';
 END IF;
 v_permission := CASE WHEN p_decision='approved'
   THEN 'projects.approve' ELSE 'projects.reject' END;
 IF auth.uid() IS NULL OR NOT public.engi_has_permission(v_permission) THEN
   RAISE EXCEPTION 'Not permitted to moderate projects' USING ERRCODE='42501';
 END IF;
 IF v_note IS NOT NULL AND char_length(v_note)>1000 THEN
   RAISE EXCEPTION 'Review note too long' USING ERRCODE='22023';
 END IF;
 IF p_decision='rejected' AND (v_note IS NULL OR char_length(v_note)<5) THEN
   RAISE EXCEPTION 'Rejection requires a reason' USING ERRCODE='22023';
 END IF;
 SELECT status INTO v_prior FROM public.project_submissions
   WHERE id=p_project_id FOR UPDATE;
 IF NOT FOUND THEN
   RAISE EXCEPTION 'Project not found' USING ERRCODE='P0002';
 END IF;
 IF v_prior<>'pending' THEN
   RAISE EXCEPTION 'Only pending projects may be reviewed' USING ERRCODE='22023';
 END IF;
 UPDATE public.project_submissions SET
   status=p_decision,updated_at=now(),
   rejection_reason=CASE WHEN p_decision='rejected' THEN v_note ELSE NULL END
 WHERE id=p_project_id;
 INSERT INTO public.project_moderation_events(
   project_id,moderator_id,from_status,to_status,review_note)
 VALUES(p_project_id,auth.uid(),v_prior,p_decision,v_note);
END;
$$;
REVOKE ALL ON FUNCTION public.engi_moderate_project(uuid,text,text)
 FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION public.engi_moderate_project(uuid,text,text)
 TO authenticated;

-- No owner account inserted automatically. After deployment, the trusted
-- operator must verify auth.users.id and bootstrap the single owner with:
-- INSERT INTO public.user_roles(user_id,role) VALUES('<verified-uuid>','owner');
-- NEVER perform that operation from Flutter, editable profiles, or a browser.
