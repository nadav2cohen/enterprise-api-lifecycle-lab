#!/usr/bin/env bash
# Inspects the local workstation and reports tool versions and auth context.
# Read-only: does not install, upgrade, or change anything.
# Usage (from repo root): ./scripts/prerequisites/check-environment.sh
set -uo pipefail

section() { printf '\n==== %s ====\n' "$1"; }
ver() {
  local name="$1"; shift
  if command -v "$name" >/dev/null 2>&1; then
    printf '%-12s %s\n' "$name" "$("$@" 2>&1 | head -1)"
  else
    printf '%-12s %s\n' "$name" "NOT INSTALLED"
  fi
}

section "Workstation"
echo "OS:           $(uname -s) $(sw_vers -productVersion 2>/dev/null || uname -r)"
echo "Architecture: $(uname -m)"
echo "Directory:    $(pwd)"
echo "Free disk:    $(df -h . | awk 'NR==2{print $4}')"
echo "Shell:        ${SHELL:-unknown}"

section "Tools"
ver az        az version --query '"azure-cli"' -o tsv
ver git       git --version
ver gh        gh --version
ver terraform terraform version
ver node      node --version
ver npm       npm --version
ver dotnet    dotnet --version
ver docker    docker --version
ver jq        jq --version
ver pandoc    pandoc --version
ver python3   python3 --version

section "Azure CLI context (AZURE_CONFIG_DIR=${AZURE_CONFIG_DIR:-~/.azure})"
if command -v az >/dev/null 2>&1; then
  az account show --query '{user:user.name, tenantId:tenantId, subscription:name, subscriptionId:id}' -o table 2>&1 || echo "Not logged in"
fi

section "GitHub CLI context (GH_CONFIG_DIR=${GH_CONFIG_DIR:-default})"
if command -v gh >/dev/null 2>&1; then
  gh auth status 2>&1 | grep -v -i token || true
fi

section "Relevant environment variables (values hidden)"
env | grep -E '^(ARM_|AZURE_|TF_|GITHUB_|GH_|LAB_)' | sed -E 's/=.*/=<set>/' || echo "(none)"
