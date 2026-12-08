#!/usr/bin/env bash
# Installs pinned, project-local binaries into tools/ (git-ignored). Never touches global tools.
#   - oasdiff 1.42.0             -> tools/bin/oasdiff          (breaking-change detection)
#   - APIOps Toolkit v7.0.4      -> tools/apiops-toolkit/{extractor,publisher}
# Every download is verified against a pinned SHA-256 (oasdiff: published checksums.txt; Toolkit: GitHub release digests).
# Node tools (APIOps CLI, Spectral) are installed separately with `npm ci` (package.json / package-lock.json).
# Usage (from repo root): ./scripts/prerequisites/install-tools.sh [--force] [--oasdiff-only]
#   --oasdiff-only: skip the Toolkit (CI governance job, Phase 11)
# Supported: macOS (arm64, x64), Linux x64. Windows: see docs/02 (PowerShell alternative).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
TOOLS="$ROOT/tools"
FORCE=""; OASDIFF_ONLY=false
for a in "$@"; do case "$a" in --force) FORCE=--force ;; --oasdiff-only) OASDIFF_ONLY=true ;; *) echo "unknown option $a" >&2; exit 2 ;; esac; done

OASDIFF_VERSION="1.42.0"
TOOLKIT_VERSION="v7.0.4"

os="$(uname -s)"; arch="$(uname -m)"
case "$os/$arch" in
  Darwin/arm64) OASDIFF_ASSET="oasdiff_${OASDIFF_VERSION}_darwin_all.tar.gz"; TK_RID="osx-arm64" ;;
  Darwin/x86_64) OASDIFF_ASSET="oasdiff_${OASDIFF_VERSION}_darwin_all.tar.gz"; TK_RID="osx-x64" ;;
  Linux/x86_64) OASDIFF_ASSET="oasdiff_${OASDIFF_VERSION}_linux_amd64.tar.gz"; TK_RID="linux-x64" ;;
  *) echo "Unsupported platform: $os/$arch" >&2; exit 1 ;;
esac

# sha256 digests from https://api.github.com/repos/Azure/apiops/releases/tags/v7.0.4 (asset "digest" field)
tk_sha() {
  case "$1" in
    extractor-osx-arm64) echo a562cfafe15b4a049472c47717a5d3949d317b981a6d951a229a188fd83f477c ;;
    publisher-osx-arm64) echo 95b29dc6cf7dded6319491827984b2709a5f7765f59e64dd22804373f783a8e8 ;;
    extractor-osx-x64)   echo f27bc7e5baa144f873075bce715239f09abc29839660cda6c3e724c9d9c39d96 ;;
    publisher-osx-x64)   echo fff8d24a1f830e04f9e8cf562435175ecebe2c68561f1e5820d42c3f8488754b ;;
    extractor-linux-x64) echo 32d1e26dcf6ccc3d512ae87069e61bbb031da59a7f2cef7af805d3b086007404 ;;
    publisher-linux-x64) echo 2c1f32d18e8b66271df1dd184a3b45a0ff5cfe4149beb178f017a7db03a88fe0 ;;
    *) echo "no digest for $1" >&2; return 1 ;;
  esac
}

sha256() { if command -v sha256sum >/dev/null; then sha256sum "$1" | awk '{print $1}'; else shasum -a 256 "$1" | awk '{print $1}'; fi; }
verify() { # file expected
  local actual; actual="$(sha256 "$1")"
  [[ "$actual" == "$2" ]] || { echo "CHECKSUM MISMATCH for $1: expected $2, got $actual" >&2; rm -f "$1"; exit 1; }
  echo "  sha256 OK $(basename "$1")"
}

tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
mkdir -p "$TOOLS/bin" "$TOOLS/apiops-toolkit"

# ---- oasdiff ----
if [[ -x "$TOOLS/bin/oasdiff" && "$FORCE" != "--force" ]] && "$TOOLS/bin/oasdiff" --version 2>/dev/null | grep -q "$OASDIFF_VERSION"; then
  echo "oasdiff $OASDIFF_VERSION already installed"
else
  echo "Installing oasdiff $OASDIFF_VERSION ($OASDIFF_ASSET)"
  base="https://github.com/oasdiff/oasdiff/releases/download/v${OASDIFF_VERSION}"
  curl -fsSL "$base/checksums.txt" -o "$tmp/checksums.txt"
  curl -fsSL "$base/$OASDIFF_ASSET" -o "$tmp/$OASDIFF_ASSET"
  verify "$tmp/$OASDIFF_ASSET" "$(awk -v f="$OASDIFF_ASSET" '$2==f{print $1}' "$tmp/checksums.txt")"
  tar -xzf "$tmp/$OASDIFF_ASSET" -C "$tmp" oasdiff
  install -m 0755 "$tmp/oasdiff" "$TOOLS/bin/oasdiff"
fi

if $OASDIFF_ONLY; then "$TOOLS/bin/oasdiff" --version; exit 0; fi

# ---- APIOps Toolkit (extractor + publisher) ----
for tool in extractor publisher; do
  dest="$TOOLS/apiops-toolkit/$tool"
  if [[ -x "$dest/$tool" && -f "$dest/.version" && "$(cat "$dest/.version")" == "$TOOLKIT_VERSION-$TK_RID" && "$FORCE" != "--force" ]]; then
    echo "APIOps Toolkit $tool $TOOLKIT_VERSION already installed"; continue
  fi
  asset="$tool-$TK_RID.zip"
  echo "Installing APIOps Toolkit $tool $TOOLKIT_VERSION ($asset)"
  curl -fsSL "https://github.com/Azure/apiops/releases/download/$TOOLKIT_VERSION/$asset" -o "$tmp/$asset"
  verify "$tmp/$asset" "$(tk_sha "$tool-$TK_RID")"
  rm -rf "$dest"; mkdir -p "$dest"
  unzip -q "$tmp/$asset" -d "$dest"
  chmod +x "$dest/$tool"
  # macOS: binaries downloaded with curl carry no quarantine attribute; remove it defensively if present.
  [[ "$os" == "Darwin" ]] && xattr -dr com.apple.quarantine "$dest" 2>/dev/null || true
  echo "$TOOLKIT_VERSION-$TK_RID" > "$dest/.version"
done

echo
echo "Installed:"
"$TOOLS/bin/oasdiff" --version
ls -1 "$TOOLS/apiops-toolkit"/*/ | grep -E '^(extractor|publisher)$' | sed 's/^/  toolkit: /'
echo "Add to PATH for this shell:  export PATH=\"$TOOLS/bin:\$PATH\"   (scripts/setup/lab-shell.sh does this)"
