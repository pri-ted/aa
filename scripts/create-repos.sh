#!/usr/bin/env bash
set -euo pipefail

ORG_OR_USER="AtomicAds"   # GitHub org
VISIBILITY="private"     # public | private
DESCRIPTION_PREFIX="Platform repo for"

REPOS=(
  service-analytics
  service-auth
  service-boilerplate-go
  service-boilerplate-nodejs
  service-boilerplate-rust
  service-bronze
  service-calculation
  service-config
  service-connector
  service-etl
  service-go-db-client
  service-go-kafka-client
  service-gold
  service-go-observability
  service-go-redis-client
  service-notification
  service-query
  service-rules
  service-rust-db-client
  service-rust-kafka-client
  service-rust-observability
  service-rust-redis-client
  service-silver
)

for repo in "${REPOS[@]}"; do
  FULL_REPO="$ORG_OR_USER/$repo"

  echo "🔍 Checking: $FULL_REPO"

  if gh repo view "$FULL_REPO" >/dev/null 2>&1; then
    echo "⏭️  Exists, skipping: $FULL_REPO"
    continue
  fi

  echo "🚀 Creating EMPTY repo: $FULL_REPO"
  gh repo create "$FULL_REPO" \
    --"$VISIBILITY" \
    --description "$DESCRIPTION_PREFIX $repo" \
    --disable-issues \
    --disable-wiki \
    --confirm

  echo "✅ Created empty repo: $FULL_REPO"
done

echo "🎉 Empty repository creation completed."
