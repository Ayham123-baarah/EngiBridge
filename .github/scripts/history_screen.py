"""Limited historical secret/path screening; never print matched content."""
import base64
import json
import re
import subprocess
from collections import Counter

def git(*args):
    return subprocess.check_output(["git", *args])

paths = set(git("log", "--all", "--format=", "--name-only", "-z").decode("utf-8", "replace").split("\0"))
sensitive = re.compile(r"(^|/)(\.env(?:\..*)?|[^/]+\.(?:backup|dump|zip|pem|key|p12|pfx)|id_rsa|id_ed25519)$", re.I)
examples = re.compile(r"\.env\.(?:example|sample|template)$", re.I)
print("Historical sensitive filename candidates (not contents):")
for path in sorted(p.strip() for p in paths if p.strip()):
    if sensitive.search(path) and not examples.search(path):
        print(json.dumps(path, ensure_ascii=True))

patterns = {
    "private-key": re.compile(rb"-----BEGIN (?:[A-Z0-9 ]+ )?PRIVATE KEY-----"),
    "github-token": re.compile(rb"(?:gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{35,})"),
    "aws-access-id": re.compile(rb"(?:AKIA|ASIA)[A-Z0-9]{16}"),
    "openai-key": re.compile(rb"sk-(?:proj-|svcacct-)?[A-Za-z0-9_-]{32,}"),
    "supabase-secret-key": re.compile(rb"sb_secret_[A-Za-z0-9_-]{20,}"),
    "database-url-with-password": re.compile(rb"postgres(?:ql)?://[^/\s:@]+:[^/\s@]+@[^/\s]+", re.I),
    "literal-jwt-secret": re.compile(rb"JWT_SECRET\s*[:=]\s*['\"]?[0-9a-fA-F]{64}(?![0-9a-fA-F])"),
}
jwt = re.compile(rb"eyJ[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+\.[A-Za-z0-9_-]+")
stats = Counter()
findings = set()
objects = git("rev-list", "--objects", "--all").splitlines()
proc = subprocess.Popen(["git", "cat-file", "--batch"], stdin=subprocess.PIPE, stdout=subprocess.PIPE)
for item in objects:
    oid, _, path = item.partition(b" ")
    if not path:
        continue
    proc.stdin.write(oid + b"\n")
    proc.stdin.flush()
    header = proc.stdout.readline().split()
    if len(header) != 3:
        raise RuntimeError("Cannot read historical object")
    size = int(header[2])
    if header[1] != b"blob" or size > 2_000_000:
        remaining = size + 1
        while remaining:
            chunk = proc.stdout.read(min(remaining, 65536))
            if not chunk:
                raise RuntimeError("Incomplete object")
            remaining -= len(chunk)
        stats["nonblob_or_large"] += 1
        continue
    data = proc.stdout.read(size)
    proc.stdout.read(1)
    if b"\0" in data[:8192]:
        stats["binary_skipped"] += 1
        continue
    stats["text_blobs_scanned"] += 1
    labels = [label for label, regex in patterns.items() if regex.search(data)]
    for token in jwt.finditer(data):
        try:
            segment = token.group().split(b".")[1]
            payload = json.loads(base64.urlsafe_b64decode(segment + b"=" * (-len(segment) % 4)))
            if isinstance(payload, dict) and payload.get("role") == "service_role":
                labels.append("jwt-service-role")
            elif isinstance(payload, dict) and payload.get("role") == "anon":
                labels.append("jwt-anon-public-candidate")
        except (ValueError, TypeError):
            pass
    for label in set(labels):
        findings.add((label, oid.decode(), path.decode("utf-8", "replace")))
        stats[label] += 1
proc.stdin.close()
if proc.wait():
    raise RuntimeError("git cat-file failed")
print("Content candidates (type, blob identifier, path; never matched values):")
for label, oid, path in sorted(findings):
    print(label, oid[:12], json.dumps(path, ensure_ascii=True))
print("Classification of database and JWT candidates (values withheld):")
for label, oid, path in sorted(findings):
    if label not in {"database-url-with-password", "literal-jwt-secret"}:
        continue
    data = git("cat-file", "blob", oid)
    if label == "database-url-with-password":
        for match in re.finditer(rb"postgres(?:ql)?://([^/\s:@]+):([^/\s@]+)@([^/\s:?#'\"]+)(?::\d+)?/([^/\s?#'\"]+)", data, re.I):
            user, password, host, db = match.groups()
            local = host.lower() in {b"localhost", b"127.0.0.1", b"postgres"}
            ci_context = path.startswith(".github/workflows/") and b"services:" in data and local and user == b"ci" and password == b"ci"
            placeholder = bool(re.search(rb"your|replace|change|example|placeholder|<password>", password, re.I))
            category = "isolated-ci-credential" if ci_context else "example-placeholder" if path.endswith(".env.example") and local and placeholder else "needs-private-review"
            print(label, oid[:12], category, "local-host" if local else "nonlocal-host", json.dumps(path))
    else:
        for match in re.finditer(rb"JWT_SECRET\s*[:=]\s*['\"]?([0-9a-fA-F]{64})(?![0-9a-fA-F])", data):
            key = match.group(1)
            known_dummy = key == b"0123456789abcdef" * 4 or len(set(key.lower())) == 1
            category = "ci-dummy-key" if path.startswith(".github/workflows/") and known_dummy else "needs-private-review"
            print(label, oid[:12], category, json.dumps(path))

print("Summary:", json.dumps(dict(stats), sort_keys=True))
print("Limited screening only; false positives and missed secrets are possible. Review candidates privately; do not publish values.")
