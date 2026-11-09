# Zero-cost local Owner RBAC Postgres test for Windows PowerShell.
# Requires Docker Desktop with Linux containers. No ports are published.
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$baseline = Join-Path $root 'supabase/tests/local_rbac_baseline.sql'
$migration = Join-Path $root 'supabase/migrations/20261109163000_app_owner_rbac.sql'
$catalog = Join-Path $root 'supabase/tests/owner_rbac_permission_checks.sql'
$integration = Join-Path $root 'supabase/tests/owner_rbac_staging_integration.sql'
foreach ($file in @($baseline,$migration,$catalog,$integration)) {
    if (-not (Test-Path $file)) { throw "Required SQL file missing: $file" }
}
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    throw 'Docker Desktop not installed. Install it and enable Linux containers.'
}
docker info *> $null
if ($LASTEXITCODE -ne 0) { throw 'Docker Desktop is not running.' }

$name = "engibridge-rbac-local-$PID"
function Assert-Exit([string]$step) {
    if ($LASTEXITCODE -ne 0) { throw "$step failed (exit $LASTEXITCODE)" }
}
function Invoke-TestSql([string]$path) {
    Get-Content -LiteralPath $path -Raw -Encoding UTF8 |
      docker exec -i $name psql -X -v ON_ERROR_STOP=1 -U postgres -d engibridge_rbac_local
    Assert-Exit "SQL: $path"
}

try {
    Write-Host 'Starting disposable PostgreSQL 17, no cloud and no published ports...'
    docker run -d --rm --pull=missing --network none --name $name `
        -e POSTGRES_PASSWORD=local-test-only -e POSTGRES_DB=engibridge_rbac_local `
        postgres:17-alpine | Out-Null
    Assert-Exit 'Start PostgreSQL'
    $ready = $false
    for ($i=0; $i -lt 60; $i++) {
        docker exec $name pg_isready -U postgres -d engibridge_rbac_local *> $null
        if ($LASTEXITCODE -eq 0) { $ready = $true; break }
        Start-Sleep -Seconds 1
    }
    if (-not $ready) { throw 'PostgreSQL was not ready' }

    Write-Host '1/5 Build synthetic profiles/Marketplace baseline'
    Invoke-TestSql $baseline
    Write-Host '2/5 Apply RBAC migration'
    Invoke-TestSql $migration
    Write-Host '3/5 Check database permissions, policies and RLS'
    Invoke-TestSql $catalog
    Write-Host '4/5 Test owner/admin/student roles, privacy and moderation'
    Get-Content -LiteralPath $integration -Raw -Encoding UTF8 |
      docker exec -i $name psql -X -v ON_ERROR_STOP=1 `
        -U postgres -d engibridge_rbac_local `
        -c "SET engi_test.allow = 'STAGING_ONLY';" -f /dev/stdin
    Assert-Exit 'Role and moderation integration test'
    Write-Host '5/5 Verify every simulated write rolled back'
    $verify = @'
DO $verify$
BEGIN
  IF EXISTS(SELECT 1 FROM public.user_roles)
    OR EXISTS(SELECT 1 FROM public.admin_permissions)
    OR EXISTS(SELECT 1 FROM public.admin_audit_log)
    OR EXISTS(SELECT 1 FROM public.marketplace_listings)
    OR EXISTS(SELECT 1 FROM public.project_submissions)
    OR EXISTS(SELECT 1 FROM public.marketplace_moderation_events)
    OR EXISTS(SELECT 1 FROM public.project_moderation_events)
  THEN
    RAISE EXCEPTION 'Rollback failed: test rows are still present';
  END IF;
END;
$verify$;
'@
    $verify | docker exec -i $name psql -X -v ON_ERROR_STOP=1 `
      -U postgres -d engibridge_rbac_local
    Assert-Exit 'Rollback verification'
    Write-Host 'PASS: isolated RBAC migration, permission and moderation checks.'
    Write-Host 'No hosted database accessed. JWT/PostgREST tests still not covered.'
}
finally {
    docker rm -f $name *> $null
}
