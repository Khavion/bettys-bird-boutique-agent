#!/usr/bin/env bash
# One-time setup for Betty's Bird Boutique agent in a Google Cloud project.
# Run from the repository root in Cloud Shell:  bash scripts/setup_gcp.sh
# Creates: Cloud SQL (MySQL) with the product table, a Cloud Storage bucket with the
# store PDFs, a Vertex AI Search data store + search app over those PDFs, and a
# local env file (~/.betty.env, never committed) with every variable the agent needs.
set -euo pipefail

PROJECT_ID="$(gcloud config get-value project 2>/dev/null)"
REGION="${REGION:-us-central1}"
INSTANCE="${INSTANCE:-betty-mysql}"
BUCKET="gs://${PROJECT_ID}-betty-docs"
DS_ID="betty-docs"
ENGINE_ID="betty-search"
ENV_FILE="$HOME/.betty.env"
API="https://discoveryengine.googleapis.com/v1/projects/${PROJECT_ID}/locations/global/collections/default_collection"

echo "Project: ${PROJECT_ID}"
gcloud services enable sqladmin.googleapis.com discoveryengine.googleapis.com \
  aiplatform.googleapis.com storage.googleapis.com --quiet

# Passwords are generated here and stored only in ~/.betty.env
if [ -f "$ENV_FILE" ]; then source "$ENV_FILE"; fi
ROOT_PW="${ROOT_PW:-$(openssl rand -hex 12)}"
MYSQL_PASSWORD="${MYSQL_PASSWORD:-$(openssl rand -hex 12)}"

write_env() {
cat > "$ENV_FILE" <<ENV
export ROOT_PW=${ROOT_PW}
export MYSQL_USER=betty_app
export MYSQL_HOST=127.0.0.1
export MYSQL_PORT=3306
export MYSQL_PASSWORD=${MYSQL_PASSWORD}
export CLOUDSQL_REGION=${REGION}
export CLOUDSQL_INSTANCE=${INSTANCE}
export GOOGLE_CLOUD_PROJECT=${PROJECT_ID}
export GOOGLE_CLOUD_LOCATION=${MODEL_LOCATION:-global}
export BETTY_MODEL=${BETTY_MODEL:-gemini-3-flash-preview}
export GOOGLE_GENAI_USE_VERTEXAI=TRUE
export DATASTORE_PROJECT_ID=${PROJECT_ID}
export DATASTORE_LOCATION=global
export DATASTORE_ENGINE_ID=${ENGINE_ID}
export TOOLBOX_URL=http://127.0.0.1:5000
ENV
chmod 600 "$ENV_FILE"
}
# Save the generated passwords before anything else, so a rerun reuses them
write_env

# 1. Cloud SQL for MySQL
if ! gcloud sql instances describe "$INSTANCE" >/dev/null 2>&1; then
  gcloud sql instances create "$INSTANCE" --database-version=MYSQL_8_0 \
    --edition=ENTERPRISE --tier=db-f1-micro --region="$REGION" \
    --storage-size=10 --root-password="$ROOT_PW" --quiet
fi
gcloud sql users create betty_app --instance="$INSTANCE" --host=% \
  --password="$MYSQL_PASSWORD" --quiet 2>/dev/null || \
  gcloud sql users set-password betty_app --instance="$INSTANCE" --host=% --password="$MYSQL_PASSWORD" --quiet

# 2. Bucket with the store documents and the SQL seed file
gcloud storage buckets describe "$BUCKET" >/dev/null 2>&1 || \
  gcloud storage buckets create "$BUCKET" --location=US --quiet
gcloud storage cp --no-clobber docs/*.pdf docs/betty_db.sql "$BUCKET/" --quiet

# 3. Load the product table and grant read access to betty_app.
# Labs often block bucket IAM changes, so load through the Cloud SQL Auth Proxy instead
# of "gcloud sql import" (which needs the instance service account to read the bucket).
gcloud sql users set-password root --instance="$INSTANCE" --host=% --password="$ROOT_PW" --quiet
CONN="$(gcloud sql instances describe "$INSTANCE" --format='value(connectionName)')"
PROXY_BIN="$(command -v cloud-sql-proxy || true)"
if [ -z "$PROXY_BIN" ]; then
  curl -sSLo /tmp/cloud-sql-proxy https://storage.googleapis.com/cloud-sql-connectors/cloud-sql-proxy/v2.14.1/cloud-sql-proxy.linux.amd64
  chmod +x /tmp/cloud-sql-proxy; PROXY_BIN=/tmp/cloud-sql-proxy
fi
"$PROXY_BIN" --port 3307 "$CONN" >/tmp/sqlproxy.log 2>&1 &
PROXY_PID=$!
sleep 6
mysql -h 127.0.0.1 -P 3307 -u root -p"$ROOT_PW" < docs/betty_db.sql
mysql -h 127.0.0.1 -P 3307 -u root -p"$ROOT_PW" -e "GRANT SELECT ON betty.* TO 'betty_app'@'%'; FLUSH PRIVILEGES;"
mysql -h 127.0.0.1 -P 3307 -u betty_app -p"$MYSQL_PASSWORD" -e "SELECT COUNT(*) AS products FROM betty.products;" || true
kill "$PROXY_PID" 2>/dev/null || true

# 4. Vertex AI Search: data store with layout parsing + chunking, then a search app
TOKEN="$(gcloud auth print-access-token)"
H=(-H "Authorization: Bearer ${TOKEN}" -H "Content-Type: application/json" -H "X-Goog-User-Project: ${PROJECT_ID}")
curl -s -X POST "${H[@]}" "${API}/dataStores?dataStoreId=${DS_ID}" -d '{
  "displayName": "Betty store documents",
  "industryVertical": "GENERIC",
  "solutionTypes": ["SOLUTION_TYPE_SEARCH"],
  "contentConfig": "CONTENT_REQUIRED",
  "documentProcessingConfig": {
    "defaultParsingConfig": {"layoutParsingConfig": {}},
    "chunkingConfig": {"layoutBasedChunkingConfig": {"chunkSize": 500, "includeAncestorHeadings": true}}
  }
}' | head -c 400; echo
sleep 20
curl -s -X POST "${H[@]}" "${API}/dataStores/${DS_ID}/branches/0/documents:import" -d "{
  \"gcsSource\": {\"inputUris\": [\"${BUCKET}/*.pdf\"], \"dataSchema\": \"content\"},
  \"reconciliationMode\": \"INCREMENTAL\"
}" | head -c 400; echo
curl -s -X POST "${H[@]}" "${API}/engines?engineId=${ENGINE_ID}" -d "{
  \"displayName\": \"Betty store search\",
  \"dataStoreIds\": [\"${DS_ID}\"],
  \"solutionType\": \"SOLUTION_TYPE_SEARCH\",
  \"searchEngineConfig\": {\"searchTier\": \"SEARCH_TIER_ENTERPRISE\", \"searchAddOns\": [\"SEARCH_ADD_ON_LLM\"]}
}" | head -c 400; echo

# 5. Env file for toolbox + ADK
write_env
echo "Done. Run: source ~/.betty.env"
