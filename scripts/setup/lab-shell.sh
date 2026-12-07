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
unset _lab_root
echo "Lab shell ready: LAB_ROOT=$LAB_ROOT AZURE_CONFIG_DIR=${AZURE_CONFIG_DIR:-<default>} GH_CONFIG_DIR=${GH_CONFIG_DIR:-<default>}"
