#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

if [ -f .env ]; then
  set -a
  # shellcheck disable=SC1091
  . ./.env
  set +a
fi

ENV="${ENV:-dev}"
GEOSERVER_ADMIN_USER="${GEOSERVER_ADMIN_USER:-admin}"
GEOSERVER_ADMIN_PASSWORD="${GEOSERVER_ADMIN_PASSWORD:-geoserver}"
GWC_URL="${GWC_URL:-http://localhost:8080/geoserver/gwc/rest}"

COMPOSE=(docker compose -f compose.yaml)
if [ -f "compose-${ENV}.yaml" ]; then
  COMPOSE+=(-f "compose-${ENV}.yaml")
fi

if ! "${COMPOSE[@]}" ps --status running --services 2>/dev/null | grep -qx geoserver; then
  echo "The geoserver container is not running. This script never starts containers." >&2
  exit 1
fi

echo "Truncating all cached tiles through the running GeoServer..."
"${COMPOSE[@]}" exec -T geoserver curl -fsS \
  -u "${GEOSERVER_ADMIN_USER}:${GEOSERVER_ADMIN_PASSWORD}" \
  -X POST -H "Content-Type: text/xml" \
  -d "<truncateAll></truncateAll>" \
  "${GWC_URL}/masstruncate"

echo "Reloading GWC configuration (disk quota)..."
"${COMPOSE[@]}" exec -T geoserver curl -fsS \
  -u "${GEOSERVER_ADMIN_USER}:${GEOSERVER_ADMIN_PASSWORD}" \
  -X POST -d "reload_configuration=1" \
  "${GWC_URL}/reload"

echo "Done. The disk quota in geoserver_data/gwc/geowebcache-diskquota.xml is now enforced."
