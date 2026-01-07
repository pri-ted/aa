#!/usr/bin/env bash

# ============================================================================
# Workspace → GitHub Sync Script (Snapshot-based, Safe, Re-runnable)
# ============================================================================

set -u  # no unset vars (NO set -e on purpose)

TARGET_REPO_URL="${1:-}"
TARGET_BRANCH="${2:-main}"
BASE_DIR="${3:-.}"

if [[ -z "$TARGET_REPO_URL" ]]; then
  echo "❌ Target repo URL required"
  exit 1
fi

command -v git >/dev/null || { echo "❌ git not installed"; exit 1; }

# ----------------------------------------------------------------------------
# Logging helpers
# ----------------------------------------------------------------------------
info()    { echo -e "\033[0;34m[INFO]\033[0m $1"; }
success() { echo -e "\033[0;32m[SUCCESS]\033[0m $1"; }
warn()    { echo -e "\033[1;33m[WARN]\033[0m $1"; }
error()   { echo -e "\033[0;31m[ERROR]\033[0m $1"; }

# ----------------------------------------------------------------------------
# Setup temp workspace
# ----------------------------------------------------------------------------
TEMP_DIR="$(mktemp -d -t workspace-sync-XXXXXX)"
TARGET_DIR="$TEMP_DIR/target"

info "Temp dir: $TEMP_DIR"

# ----------------------------------------------------------------------------
# Clone or init target repo
# ----------------------------------------------------------------------------
if git ls-remote "$TARGET_REPO_URL" &>/dev/null; then
  info "Cloning target repo"
  git clone "$TARGET_REPO_URL" "$TARGET_DIR"
else
  error "Target repo does not exist or no access"
  exit 1
fi

cd "$TARGET_DIR" || exit 1

git checkout "$TARGET_BRANCH" 2>/dev/null || git checkout -b "$TARGET_BRANCH"

# ----------------------------------------------------------------------------
# Scan for git repos
# ----------------------------------------------------------------------------
cd "$BASE_DIR" || exit 1
BASE_DIR_ABS="$(pwd)"

mapfile -t REPOS < <(
  find . -type d -name ".git" \
    | sed 's|/.git$||' \
    | grep -v "^.$" \
    | sort
)

if [[ "${#REPOS[@]}" -eq 0 ]]; then
  warn "No git repos found"
  exit 0
fi

success "Found ${#REPOS[@]} repositories"

# ----------------------------------------------------------------------------
# Process repos
# ----------------------------------------------------------------------------
PROCESSED=0

for repo in "${REPOS[@]}"; do
  REL_PATH="${repo#./}"
  SRC_PATH="$BASE_DIR_ABS/$REL_PATH"

  info "Syncing: $REL_PATH"

  cd "$SRC_PATH" || { warn "Cannot access $REL_PATH"; continue; }

  # Skip repos without commits
  if ! git rev-parse HEAD &>/dev/null; then
    warn "  Skipping (no commits)"
    continue
  fi

  ARCHIVE="$TEMP_DIR/repo.tar.gz"

  # Create archive of tracked files
  git ls-files -z \
    | tar --null -T - -czf "$ARCHIVE"

  # Extract into target repo
  cd "$TARGET_DIR" || exit 1
  mkdir -p "$REL_PATH"
  tar -xzf "$ARCHIVE" -C "$REL_PATH"

  git add "$REL_PATH"

  if git diff --cached --quiet; then
    warn "  No changes"
  else
    git commit -m "sync: $REL_PATH

Source: $REL_PATH
Synced: $(date -u +"%Y-%m-%d %H:%M:%S UTC")
"
    success "  Committed"
    ((PROCESSED++))
  fi

  rm -f "$ARCHIVE"
done

# ----------------------------------------------------------------------------
# Push
# ----------------------------------------------------------------------------
cd "$TARGET_DIR" || exit 1

if [[ "$PROCESSED" -gt 0 ]]; then
  info "Pushing $PROCESSED updates"
  git push -u origin "$TARGET_BRANCH"
  success "Push complete"
else
  warn "Nothing to push"
fi

# ----------------------------------------------------------------------------
# Cleanup
# ----------------------------------------------------------------------------
rm -rf "$TEMP_DIR"
success "Done"
