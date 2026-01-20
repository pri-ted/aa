#!/bin/bash
set -e

# ==============================================================================
# USAGE & VALIDATION
# ==============================================================================
if [ "$#" -lt 2 ]; then
  echo "Usage: $0 <ORG_NAME> \"<COMMIT_MESSAGE>\""
  echo "Example:"
  echo "  $0 pri-ted \"chore: initial repo setup\""
  exit 1
fi

ORG_NAME="$1"
MESSAGE="$2"

# ==============================================================================
# PATHS
# ==============================================================================
ROOT_DIR=$(pwd)
SERVICES_DIR="$ROOT_DIR/services"
INFRASTRUCTURE_DIR="$ROOT_DIR/infrastructure"

# ==============================================================================
# COMMON GITIGNORES
# ==============================================================================
GO_GITIGNORE=$'bin/\nvendor/\n*.exe\n*.exe~\n*.dll\n*.so\n*.dylib\n*.test\n*.out\ncoverage.txt\n*.log\n/server\n.env'
RUST_GITIGNORE=$'/target\n**/*.rs.bk\nCargo.lock\n.env'
NODE_GITIGNORE=$'node_modules/\ndist/\ncoverage/\n.env\n.DS_Store'

echo "Using GitHub ORG : $ORG_NAME"
echo "Commit message   : $MESSAGE"
echo "Root directory   : $ROOT_DIR"
echo "=================================================="

# ==============================================================================
# SERVICES
# ==============================================================================
echo "Initializing repositories in $SERVICES_DIR..."

for d in "$SERVICES_DIR"/*/; do
  [ -d "$d" ] || continue

  SERVICE_NAME=$(basename "$d")
  echo "Processing service: $SERVICE_NAME"
  cd "$d"

  # .gitignore
  if [ ! -f ".gitignore" ]; then
    if [ -f "go.mod" ]; then
      echo "$GO_GITIGNORE" > .gitignore
      echo "Created Go .gitignore"
    elif [ -f "Cargo.toml" ]; then
      echo "$RUST_GITIGNORE" > .gitignore
      echo "Created Rust .gitignore"
    elif [ -f "package.json" ]; then
      echo "$NODE_GITIGNORE" > .gitignore
      echo "Created Node .gitignore"
    else
      echo -e "bin/\n.env" > .gitignore
      echo "Created default .gitignore"
    fi
  fi

  # git init
  if [ ! -d ".git" ]; then
    git init -b main
    echo "Initialized git repo"
  fi

  # git remote
  REMOTE_URL="git@github.com:${ORG_NAME}/${SERVICE_NAME}.git"
  if git remote | grep -q origin; then
    git remote set-url origin "$REMOTE_URL"
  else
    git remote add origin "$REMOTE_URL"
  fi
  echo "Remote set to $REMOTE_URL"

  # commit
  git add -A
  if git status --porcelain | grep -q .; then
    git commit -m "$MESSAGE"
    echo "Committed"
  else
    echo "Nothing to commit"
  fi

  # push (non-fatal)
  echo "Attempting to push..."
  git push -u origin main || echo "WARNING: Push failed for $SERVICE_NAME"

  cd "$ROOT_DIR"
  echo "----------------------------------------"
done

# ==============================================================================
# INFRASTRUCTURE
# ==============================================================================
echo "Initializing repositories in $INFRASTRUCTURE_DIR..."

for d in "$INFRASTRUCTURE_DIR"/*/; do
  [ -d "$d" ] || continue

  INFRASTRUCTURE_NAME=$(basename "$d")
  echo "Processing infra: $INFRASTRUCTURE_NAME"
  cd "$d"

  if [ ! -f ".gitignore" ]; then
    echo -e "bin/\n.env" > .gitignore
    echo "Created default .gitignore"
  fi

  if [ ! -d ".git" ]; then
    git init -b main
    echo "Initialized git repo"
  fi

  REMOTE_URL="git@github.com:${ORG_NAME}/${INFRASTRUCTURE_NAME}.git"
  if git remote | grep -q origin; then
    git remote set-url origin "$REMOTE_URL"
  else
    git remote add origin "$REMOTE_URL"
  fi
  echo "Remote set to $REMOTE_URL"

  git add -A
  if git status --porcelain | grep -q .; then
    git commit -m "$MESSAGE"
    echo "Committed"
  else
    echo "Nothing to commit"
  fi

  echo "Attempting to push..."
  git push -u origin main || echo "WARNING: Push failed for $INFRASTRUCTURE_NAME"

  cd "$ROOT_DIR"
  echo "----------------------------------------"
done

echo "✅ Done."
