#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

PACKAGE_FILE="package.nix"
UPSTREAM_REPO="ardia-browser/ardia"

CHECK_ONLY=false
RUN_BUILD=true

usage() {
  cat <<'EOF'
Usage: ./update.sh [OPTIONS]

Check for the latest Ardia Browser Linux x64 release and update package.nix.

Options:
  --check      Only check if a newer version is available without modifying files
  --no-build   Update package.nix without running 'nix build .#default'
  -h, --help   Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --check)
      CHECK_ONLY=true
      shift
      ;;
    --no-build)
      RUN_BUILD=false
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Error: Unknown option '$1'" >&2
      usage >&2
      exit 1
      ;;
  esac
done

for cmd in curl python3 nix-prefetch-url nix; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Error: Required command '$cmd' not found in PATH." >&2
    exit 1
  fi
done

if [[ ! -f "$PACKAGE_FILE" ]]; then
  echo "Error: '$PACKAGE_FILE' not found in $SCRIPT_DIR" >&2
  exit 1
fi

CURRENT_VERSION=$(python3 - "$PACKAGE_FILE" <<'EOF'
import re, sys

with open(sys.argv[1], "r", encoding="utf-8") as f:
    content = f.read()

m = re.search(r'^\s*version\s*=\s*"([^"]+)";', content, flags=re.MULTILINE)
if not m:
    raise SystemExit("Could not find version in package.nix")
print(m.group(1))
EOF
)

TMP_JSON="$(mktemp)"
trap 'rm -f "$TMP_JSON"' EXIT

CURL_ARGS=(
  -fsSL
  -H "Accept: application/vnd.github+json"
)
TOKEN="${GH_TOKEN:-${GITHUB_TOKEN:-}}"
if [[ -n "$TOKEN" ]]; then
  CURL_ARGS+=(-H "Authorization: Bearer ${TOKEN}")
fi

curl "${CURL_ARGS[@]}" \
  "https://api.github.com/repos/${UPSTREAM_REPO}/releases?per_page=100" \
  -o "$TMP_JSON"

RELEASE_INFO=$(python3 - "$TMP_JSON" <<'EOF'
import json, re, sys

with open(sys.argv[1], "r", encoding="utf-8") as f:
    releases = json.load(f)
pattern = re.compile(r"^Ardia-.*-linux-(x64|x86_64)\.tar\.(xz|gz)$", re.IGNORECASE)

for rel in releases:
    if rel.get("draft"):
        continue
    tag = rel.get("tag_name", "")
    if not re.match(r"^v[0-9]", tag):
        continue
    for asset in rel.get("assets", []):
        name = asset.get("name", "")
        if pattern.match(name) and "symbols" not in name.lower() and "source" not in name.lower():
            print(tag.lstrip("v"))
            print(asset["browser_download_url"])
            sys.exit(0)

raise SystemExit("No matching Linux x64/x86_64 release asset found")
EOF
)

LATEST_VERSION=$(printf '%s\n' "$RELEASE_INFO" | sed -n '1p')
ASSET_URL=$(printf '%s\n' "$RELEASE_INFO" | sed -n '2p')

echo "Current version: ${CURRENT_VERSION}"
echo "Latest version:  ${LATEST_VERSION}"
echo "Asset URL:       ${ASSET_URL}"

if [[ "$CURRENT_VERSION" == "$LATEST_VERSION" ]]; then
  echo "Already up to date."
  exit 0
fi

if [[ "$CHECK_ONLY" == true ]]; then
  echo "Update available: ${CURRENT_VERSION} -> ${LATEST_VERSION}"
  exit 0
fi

echo "Prefetching release tarball..."
PREFETCH_HASH=$(nix-prefetch-url "$ASSET_URL")
SRI_HASH=$(nix hash convert --hash-algo sha256 --to sri "$PREFETCH_HASH")
echo "New SRI hash:    ${SRI_HASH}"

NEW_VERSION="$LATEST_VERSION" NEW_URL="$ASSET_URL" NEW_SRI_HASH="$SRI_HASH" \
  python3 - "$PACKAGE_FILE" <<'EOF'
import os, re, sys

path = sys.argv[1]
with open(path, "r", encoding="utf-8") as f:
    content = f.read()

updates = {
    "version": os.environ["NEW_VERSION"],
    "url": os.environ["NEW_URL"],
    "hash": os.environ["NEW_SRI_HASH"],
}

for field, value in updates.items():
    content, count = re.subn(
        rf'(^\s*{field}\s*=\s*")[^"]+(";)',
        lambda m, v=value: f"{m.group(1)}{v}{m.group(2)}",
        content,
        count=1,
        flags=re.MULTILINE,
    )
    if count != 1:
        raise SystemExit(f"Failed to update {field} in {path} (matches={count})")

with open(path, "w", encoding="utf-8") as f:
    f.write(content)
EOF

echo "Updated ${PACKAGE_FILE}: ${CURRENT_VERSION} -> ${LATEST_VERSION}"

if [[ "$RUN_BUILD" == true ]]; then
  echo "Verifying build with 'nix build .#default'..."
  nix build .#default --print-build-logs
  echo "Build succeeded."
fi
