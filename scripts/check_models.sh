#!/usr/bin/env bash
# Prints which Gemini models this project can call on Vertex AI.
# Usage: bash scripts/check_models.sh [model ...]
P="$(gcloud config get-value project 2>/dev/null)"
T="$(gcloud auth print-access-token)"
echo "Gemini publisher models listed for this project:"
curl -s -H "Authorization: Bearer $T" -H "x-goog-user-project: $P" \
  "https://us-central1-aiplatform.googleapis.com/v1beta1/publishers/google/models?pageSize=300" \
  | grep -o '"name": "publishers/google/models/gemini[^"]*"' | sed 's/.*models\///; s/"$//' | sort -u | tr '\n' ' '; echo
MODELS=("$@")
[ ${#MODELS[@]} -eq 0 ] && MODELS=(gemini-3-flash gemini-3-flash-preview gemini-3.0-flash gemini-3-pro gemini-2.5-flash gemini-2.5-pro gemini-2.0-flash)
for loc in global us-central1; do
  host="${loc}-aiplatform.googleapis.com"; [ "$loc" = global ] && host="aiplatform.googleapis.com"
  for m in "${MODELS[@]}"; do
    code=$(curl -s -o /tmp/m.json -w '%{http_code}' -X POST -H "Authorization: Bearer $T" -H 'Content-Type: application/json' \
      "https://${host}/v1/projects/${P}/locations/${loc}/publishers/google/models/${m}:generateContent" \
      -d '{"contents":[{"role":"user","parts":[{"text":"Say OK"}]}]}')
    echo "${loc} ${m} -> ${code} $(head -c 90 /tmp/m.json | tr '\n' ' ')"
  done
done
