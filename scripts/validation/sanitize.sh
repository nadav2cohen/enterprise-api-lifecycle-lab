#!/usr/bin/env bash
# Sanitizes text evidence/docs IN PLACE before they are committed to a (public) repository.
#  - Replaces the tenant ID / subscription ID (full or "prefix-…" form) with placeholders
#  - Masks any other GUID
#  - Replaces the tenant domain / tenant short name and subscription name with placeholders
#  - Redacts subscription keys and bearer tokens
# Values come from config/lab.env. Usage: ./scripts/validation/sanitize.sh <file> [file...]
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
ENV_FILE="${LAB_ENV_FILE:-$ROOT/config/lab.env}"
[[ -f "$ENV_FILE" ]] && { set -a; source "$ENV_FILE"; set +a; }

export S_TENANT_ID="${AZURE_TENANT_ID:-__none__}"
export S_SUB_ID="${AZURE_SUBSCRIPTION_ID:-__none__}"
export S_DOMAIN="${EXPECTED_TENANT_DOMAIN:-__none__}"
export S_SHORT="${EXPECTED_TENANT_DOMAIN%%.*}"
export S_SUB_NAME="${AZURE_SUBSCRIPTION_NAME:-__none__}"
export S_EXTRA="${SANITIZE_EXTRA_PATTERNS:-}"   # optional "regex=>replacement;;regex=>replacement"

for f in "$@"; do
  perl -pi -e '
    BEGIN { ($t8)=($ENV{S_TENANT_ID}=~/^(.{8})/); ($s8)=($ENV{S_SUB_ID}=~/^(.{8})/); }
    s/\Q$ENV{HOME}\E/~/g;
    s/\Q$ENV{S_SUB_NAME}\E/<subscription-name>/g if $ENV{S_SUB_NAME} ne "__none__";
    s/\Q$ENV{S_TENANT_ID}\E/<tenant-id>/gi; s/\Q$ENV{S_SUB_ID}\E/<subscription-id>/gi;
    if ($t8) { s/\b\Q$t8\E-[0-9a-fx…-]*/<tenant-id>/gi; }
    if ($s8) { s/\b\Q$s8\E-[0-9a-fx…-]*/<subscription-id>/gi; }
    s/\b[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\b/<guid>/gi;
    s/\Q$ENV{S_DOMAIN}\E/<tenant-domain>/gi if $ENV{S_DOMAIN} ne "__none__";
    s/\b\Q$ENV{S_SHORT}\E\b/<tenant>/gi if $ENV{S_SHORT} && $ENV{S_SHORT} ne "__none__";
    s/("?(?:Ocp-Apim-Subscription-Key|subscription-key|primaryKey|secondaryKey)"?\s*[:=]\s*"?)[A-Za-z0-9]{16,}/$1<redacted>/gi;
    s/(Bearer\s+)[A-Za-z0-9\-_.]{20,}/$1<redacted>/g;
    for my $pair (split /;;/, $ENV{S_EXTRA}) { my ($re,$rep)=split /=>/, $pair, 2; next unless defined $rep; s/$re/$rep/g; }
  ' "$f"
done
