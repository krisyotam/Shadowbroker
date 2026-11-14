#!/bin/sh
# Build the frontend on stargate (never on moirai) and swap it into the
# local container. docker-compose.override.yml mounts $out over /app.
set -eu
cd "$(dirname "$0")/.."

host=${SB_BUILD_HOST:-server}
remote=/mnt/storage/claude-work/shadowbroker-frontend
out=/mnt/storage/krisyotam/work/shadowbroker/frontend-app

owner=$(ssh "$host" 'echo $(id -u):$(id -g)')
trap 'ssh "$host" "rm -rf $remote"' EXIT

rsync -a --delete --exclude node_modules --exclude .next --exclude '.env*' \
	frontend/ "$host:$remote/"

# Same steps as frontend/Dockerfile, in the same base image.
ssh "$host" "docker run --rm --cpus 4 --memory 6g -e NEXT_TELEMETRY_DISABLED=1 \
	-v $remote:/app -w /app node:20-alpine sh -c '
		apk add --no-cache libc6-compat >/dev/null &&
		npm ci --no-audit --no-fund &&
		npm run build &&
		cp -r public .next/standalone/ &&
		cp -r .next/static .next/standalone/.next/
		rc=\$?; chown -R $owner /app; exit \$rc'"

mkdir -p "$out"
rsync -a --delete "$host:$remote/.next/standalone/" "$out/"
podman-compose up -d --force-recreate --no-deps frontend
