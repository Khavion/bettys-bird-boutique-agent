#!/usr/bin/env bash
# Creates (or finishes creating) the Vertex AI Search data store + search app for the store PDFs.
# Safe to rerun. Usage from the repo root in Cloud Shell: bash scripts/setup_search.sh
set -uo pipefail
PROJECT_ID="$(gcloud config get-value project 2>/dev/null)"
BUCKET="gs://${PROJECT_ID}-betty-docs"
DS_ID="betty-docs"
ENGINE_ID="betty-search"
API="https://discoveryengine.googleapis.com/v1/projects/${PROJECT_ID}/locations/global/collections/default_collection"
TOKEN="$(gcloud auth print-access-token)"
H=(-H "Authorization: Bearer ${TOKEN}" -H "Content-Type: application/json" -H "X-Goog-User-Project: ${PROJECT_ID}")

ds_exists() { curl -s "${H[@]}" "${API}/dataStores/${DS_ID}" | grep -q '"name"'; }

for attempt in 1 2 3 4 5; do
  ds_exists && break
  echo "Creating data store (attempt ${attempt})"
  if [ "$attempt" -le 2 ]; then
    BODY='{"displayName":"Betty store documents","industryVertical":"GENERIC","solutionTypes":["SOLUTION_TYPE_SEARCH"],"contentConfig":"CONTENT_REQUIRED","documentProcessingConfig":{"defaultParsingConfig":{"layoutParsingConfig":{}},"chunkingConfig":{"layoutBasedChunkingConfig":{"chunkSize":500,"includeAncestorHeadings":true}}}}'
  else
    BODY='{"displayName":"Betty store documents","industryVertical":"GENERIC","solutionTypes":["SOLUTION_TYPE_SEARCH"],"contentConfig":"CONTENT_REQUIRED"}'
  fi
  curl -s -X POST "${H[@]}" "${API}/dataStores?dataStoreId=${DS_ID}" -d "$BODY" | head -c 300; echo
  sleep 20
done
ds_exists || { echo "Data store still missing; open AI Applications in the console once to activate the API, then rerun."; exit 1; }
echo "Data store ready"

curl -s -X POST "${H[@]}" "${API}/dataStores/${DS_ID}/branches/0/documents:import" -d "{
  \"gcsSource\": {\"inputUris\": [\"${BUCKET}/*.pdf\"], \"dataSchema\": \"content\"},
  \"reconciliationMode\": \"INCREMENTAL\"
}" | head -c 300; echo

if ! curl -s "${H[@]}" "${API}/engines/${ENGINE_ID}" | grep -q '"name"'; then
  curl -s -X POST "${H[@]}" "${API}/engines?engineId=${ENGINE_ID}" -d "{
    \"displayName\": \"Betty store search\",
    \"dataStoreIds\": [\"${DS_ID}\"],
    \"solutionType\": \"SOLUTION_TYPE_SEARCH\",
    \"searchEngineConfig\": {\"searchTier\": \"SEARCH_TIER_ENTERPRISE\", \"searchAddOns\": [\"SEARCH_ADD_ON_LLM\"]}
  }" | head -c 300; echo
fi
echo "Search app requested. Document import takes a few minutes; check with:"
echo "  curl -s -H \"Authorization: Bearer \$(gcloud auth print-access-token)\" ${API}/dataStores/${DS_ID}/branches/0/documents | head"
