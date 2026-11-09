#!/usr/bin/env bash
# Zero-cost, isolated Owner RBAC database smoke/integration test.
# Requires: Docker Engine/desktop running and PostgreSQL 17 image available
# (Docker downloads the image once if missing). No network port is published.
set -Eeuo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
baseline="$repo_root/supabase/tests/local_rbac_baseline.sql"
migration="$repo_root/supabase/migrations/20261109163000_app_owner_rbac.sql"
catalog="$repo_root/supabase/tests/owner_rbac_permission_checks.sql"
integration="$repo_root/supabase/tests/owner_rbac_staging_integration.sql"

for f in "$baseline" "$migration" "$catalog" "$integration"; do
  [[ -f "$f" ]] || { echo "Missing required file: $f" >&2; exit 1; }
done

command -v docker >/dev/null || {
  echo "Docker is not installed; install and start Docker Desktop/Engine." >&2
  exit 1
}
docker info >/dev/null 2>&1 || {
  echo "Docker is not running or is not accessible." >&2
  exit 1
}

name="engibridge-rbac-local-$$"
cleanup() {
  docker rm -f "$name" >/dev/null 2>&1 || true
}
trap cleanup EXIT

echo "Creating isolated PostgreSQL 17 test container (no published ports)..."
docker run -d --rm --name "$name" \
  --pull=missing --network none \
  -e POSTGRES_PASSWORD=local-test-only \
  -e POSTGRES_DB=engibridge_rbac_local \
  postgres:17-alpine >/dev/null

ready=0
for i in $(seq 1 60); do
  if docker exec "$name" pg_isready -U postgres -d engibridge_rbac_local >/dev/null 2>&1; then
    ready=1
    break
  fi
  sleep 1
done
[[ "$ready" -eq 1 ]] || { echo "Local PostgreSQL did not become ready" >&2; exit 1; }

# -X ignores user psql startup files and ON_ERROR_STOP prevents false passes.
psql_local() {
  docker exec -i "$name" psql -X -v ON_ERROR_STOP=1 \
    -U postgres -d engibridge_rbac_local "$@"
}

echo "1/5: Install synthetic auth/profiles and exact Marketplace foundation..."
psql_local < "$baseline" >/dev/null

echo "2/5: Apply Owner RBAC SQL migration to disposable PostgreSQL..."
psql_local < "$migration" >/dev/null

echo "3/5: Verify RLS, SQL grants, functions and policies..."
psql_local < "$catalog"

echo "4/5: Run role/visibility/moderation checks inside ROLLBACK transaction..."
# -c and stdin are executed on the SAME psql connection. No real tokens used.
psql_local -c "SET engi_test.allow = 'STAGING_ONLY';" -f /dev/stdin < "$integration"

echo "5/5: Verify test data was rolled back..."
psql_local -c "
DO \$verify\$
BEGIN
  IF EXISTS(SELECT 1 FROM public.user_roles)
    OR EXISTS(SELECT 1 FROM public.admin_permissions)
    OR EXISTS(SELECT 1 FROM public.admin_audit_log)
    OR EXISTS(SELECT 1 FROM public.marketplace_listings)
    OR EXISTS(SELECT 1 FROM public.project_submissions)
    OR EXISTS(SELECT 1 FROM public.marketplace_moderation_events)
    OR EXISTS(SELECT 1 FROM public.project_moderation_events)
  THEN
    RAISE EXCEPTION 'Test cleanup failed: data was not rolled back';
  END IF;
END;
\$verify\$;
"

echo "PASS: RBAC migration + SQL catalog checks + simulated roles and RLS."
echo "Container will be removed. No hosted Supabase database was accessed."
echo "Note: actual Supabase JWT/PostgREST integration is not covered."
