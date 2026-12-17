#!/usr/bin/env bash
# Dump the Umami database and stream it to S3.
# Runs nightly from systemd/umami-backup.timer. Usage: scripts/backup.sh
set -euo pipefail

APP_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$APP_DIR"

set -a
# shellcheck disable=SC1091
source .env
set +a

: "${BACKUP_S3_BUCKET:?Set BACKUP_S3_BUCKET in .env}"
: "${AWS_ACCESS_KEY_ID:?Set AWS_ACCESS_KEY_ID in .env}"
: "${AWS_SECRET_ACCESS_KEY:?Set AWS_SECRET_ACCESS_KEY in .env}"
PREFIX="${BACKUP_S3_PREFIX:-postgres}"
KEY="${PREFIX}/umami-$(date -u +%Y%m%dT%H%M%SZ).dump"

# Custom format is already compressed and is what scripts/restore.sh expects.
docker compose exec -T db pg_dump -U umami -d umami -Fc \
  | docker run --rm -i \
      -e AWS_ACCESS_KEY_ID -e AWS_SECRET_ACCESS_KEY -e AWS_REGION \
      amazon/aws-cli:latest \
      s3 cp - "s3://${BACKUP_S3_BUCKET}/${KEY}" --only-show-errors

echo "Uploaded s3://${BACKUP_S3_BUCKET}/${KEY}"
