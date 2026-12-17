#!/usr/bin/env bash
# Restore a pg_dump custom-format file into the running db container.
# Download the dump with your own AWS credentials first (the server's key is
# write-only), copy it to the server, then: scripts/restore.sh umami-XXXX.dump
set -euo pipefail

DUMP="${1:?Usage: scripts/restore.sh <file.dump>}"
APP_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$APP_DIR"

read -r -p "This replaces the current Umami database. Continue? [y/N] " answer
[[ "$answer" == "y" || "$answer" == "Y" ]] || exit 1

docker compose stop umami
docker compose exec -T db pg_restore -U umami -d umami --clean --if-exists --no-owner < "$DUMP"
docker compose start umami
echo "Restore complete."
