#!/usr/bin/env bash
# Starts MCP Toolbox for Databases on port 5000 with tools.yaml.
set -euo pipefail
source "$HOME/.betty.env"
VERSION="${TOOLBOX_VERSION:-v0.18.0}"
if [ ! -x ./toolbox ]; then
  curl -sSfL -o toolbox "https://storage.googleapis.com/genai-toolbox/${VERSION}/linux/amd64/toolbox"
  chmod +x toolbox
fi
# Cloud SQL Auth Proxy gives toolbox a local MySQL endpoint for the "mysql" source
export MYSQL_HOST="${MYSQL_HOST:-127.0.0.1}" MYSQL_PORT="${MYSQL_PORT:-3306}"
if ! (echo > /dev/tcp/$MYSQL_HOST/$MYSQL_PORT) 2>/dev/null; then
  PROXY_BIN="$(command -v cloud-sql-proxy || true)"
  if [ -z "$PROXY_BIN" ]; then
    curl -sSLo /tmp/cloud-sql-proxy https://storage.googleapis.com/cloud-sql-connectors/cloud-sql-proxy/v2.14.1/cloud-sql-proxy.linux.amd64
    chmod +x /tmp/cloud-sql-proxy; PROXY_BIN=/tmp/cloud-sql-proxy
  fi
  CONN="${GOOGLE_CLOUD_PROJECT}:${CLOUDSQL_REGION}:${CLOUDSQL_INSTANCE}"
  "$PROXY_BIN" --address "$MYSQL_HOST" --port "$MYSQL_PORT" "$CONN" >/tmp/sqlproxy-toolbox.log 2>&1 &
  sleep 5
fi
./toolbox --tools-file tools.yaml --port 5000
