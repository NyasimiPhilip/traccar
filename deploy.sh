#!/bin/bash
# Rebuilds Traccar (backend + web) and deploys to the maxguard production server.
# Usage: ./deploy.sh            -> build + deploy backend jar and web assets
#        ./deploy.sh --libs     -> also redeploy lib/ (only needed if dependencies changed)
set -e

export JAVA_HOME="/c/Program Files/Eclipse Adoptium/jdk-21.0.13.10002-hotspot"
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_DIR"

echo "==> Building backend..."
./gradlew.bat assemble

echo "==> Building web frontend..."
(cd traccar-web && npm run build)

echo "==> Deploying backend jar..."
scp target/tracker-server.jar maxguard:/opt/traccar/tracker-server.jar.new
ssh maxguard "mv /opt/traccar/tracker-server.jar.new /opt/traccar/tracker-server.jar"

if [[ "$1" == "--libs" ]]; then
  echo "==> Deploying dependency libs (this changed, so re-syncing lib/)..."
  TMP="$REPO_DIR/.deploy-lib.tar.gz"
  tar -czf "$TMP" -C target lib
  scp "$TMP" maxguard:/tmp/deploy-lib.tar.gz
  ssh maxguard "rm -rf /opt/traccar/lib && mkdir -p /opt/traccar/lib && tar -xzf /tmp/deploy-lib.tar.gz -C /opt/traccar && rm /tmp/deploy-lib.tar.gz"
  rm "$TMP"
fi

echo "==> Deploying web assets..."
TMP="$REPO_DIR/.deploy-web.tar.gz"
tar -czf "$TMP" -C traccar-web build
scp "$TMP" maxguard:/tmp/deploy-web.tar.gz
ssh maxguard "rm -rf /opt/traccar/web && mkdir -p /opt/traccar/web && tar -xzf /tmp/deploy-web.tar.gz -C /opt/traccar/web --strip-components=1 && rm /tmp/deploy-web.tar.gz"
rm "$TMP"

echo "==> Restarting traccar service..."
ssh maxguard "systemctl restart traccar && sleep 3 && systemctl is-active traccar"

echo "==> Done. https://maxguardmobility.online"
