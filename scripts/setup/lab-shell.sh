#!/usr/bin/env bash
# Source this file in every terminal used for the lab:
#   source scripts/setup/lab-shell.sh
# It loads config/lab.env, isolates Azure CLI / GitHub CLI profiles (if configured), and adds ~/.local/bin to PATH.
# It does not modify shell profile files.

_lab_root="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")/../.." && pwd)"
if [[ -f "$_lab_root/config/lab.env" ]]; then
  set -a; source "$_lab_root/config/lab.env"; set +a
else
  echo "WARNING: $_lab_root/config/lab.env not found (copy config/lab.env.example)." >&2
fi
[[ -n "${AZURE_CONFIG_DIR:-}" ]] && export AZURE_CONFIG_DIR
[[ -n "${GH_CONFIG_DIR:-}" ]] && export GH_CONFIG_DIR
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac
export LAB_ROOT="$_lab_root"

# Terraform inputs (no *.tfvars needed; CI sets the same TF_VAR_* / ARM_* from GitHub Environment variables).
[[ -n "${AZURE_SUBSCRIPTION_ID:-}" ]] && export ARM_SUBSCRIPTION_ID="$AZURE_SUBSCRIPTION_ID"
[[ -n "${AZURE_TENANT_ID:-}" ]] && export ARM_TENANT_ID="$AZURE_TENANT_ID"
[[ -n "${AZURE_LOCATION:-}" ]] && export TF_VAR_location="$AZURE_LOCATION"
[[ -n "${AZURE_APP_SERVICE_LOCATION:-}" ]] && export TF_VAR_app_service_location="$AZURE_APP_SERVICE_LOCATION"
[[ -n "${LAB_PREFIX:-}" ]] && export TF_VAR_prefix="$LAB_PREFIX"
[[ -n "${LAB_SUFFIX:-}" ]] && export TF_VAR_suffix="$LAB_SUFFIX"
[[ -n "${LAB_OWNER_TAG:-}" ]] && export TF_VAR_owner_tag="$LAB_OWNER_TAG"
[[ -n "${LAB_APIM_PUBLISHER_EMAIL:-}" ]] && export TF_VAR_apim_publisher_email="$LAB_APIM_PUBLISHER_EMAIL"
[[ -n "${GITHUB_OWNER:-}" && -n "${GITHUB_REPO:-}" ]] && export TF_VAR_github_repository="$GITHUB_OWNER/$GITHUB_REPO"
[[ -n "${GITHUB_OIDC_SUBJECT_PREFIX:-}" ]] && export TF_VAR_github_oidc_subject_prefix="$GITHUB_OIDC_SUBJECT_PREFIX"

# Project-local tools (scripts/prerequisites/install-tools.sh, npm ci).
case ":$PATH:" in *":$_lab_root/tools/bin:"*) ;; *) export PATH="$_lab_root/tools/bin:$_lab_root/node_modules/.bin:$PATH" ;; esac
export APIOPS_TOOLKIT_DIR="$_lab_root/tools/apiops-toolkit"

# Derived resource names (same convention as infrastructure/terraform/modules/naming).
if [[ -n "${LAB_PREFIX:-}" && -n "${LAB_SUFFIX:-}" ]]; then
  export LAB_RG_SHARED="rg-$LAB_PREFIX-shared" LAB_RG_DEV="rg-$LAB_PREFIX-dev" LAB_RG_PROD="rg-$LAB_PREFIX-prod"
  export LAB_APIM_DEV="apim-$LAB_PREFIX-dev-$LAB_SUFFIX" LAB_APIM_PROD="apim-$LAB_PREFIX-prod-$LAB_SUFFIX"
  export LAB_APP_DEV="app-orders-api-dev-$LAB_SUFFIX" LAB_APP_PROD="app-orders-api-prod-$LAB_SUFFIX"
  export LAB_APIC="apic-$LAB_PREFIX-$LAB_SUFFIX" LAB_LAW="law-$LAB_PREFIX-$LAB_SUFFIX"
fi
# Local-only secrets (git-ignored), e.g. the JWT test client secret created by bootstrap-entra.sh.
[[ -f "$_lab_root/config/secrets.local.env" ]] && { set -a; source "$_lab_root/config/secrets.local.env"; set +a; }
unset _lab_root
echo "Lab shell ready: LAB_ROOT=$LAB_ROOT AZURE_CONFIG_DIR=${AZURE_CONFIG_DIR:-<default>} GH_CONFIG_DIR=${GH_CONFIG_DIR:-<default>}"
