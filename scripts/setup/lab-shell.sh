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
unset _lab_root
echo "Lab shell ready: LAB_ROOT=$LAB_ROOT AZURE_CONFIG_DIR=${AZURE_CONFIG_DIR:-<default>} GH_CONFIG_DIR=${GH_CONFIG_DIR:-<default>}"
