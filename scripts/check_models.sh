#!/usr/bin/env bash
# Prints which Gemini models this project can call on Vertex AI, per location.
# Usage: bash scripts/check_models.sh
P="$(gcloud config get-value project 2>/dev/null)"
T="$(gcloud auth print-access-token)"
for loc in global us-central1 us-east4; do
  for m in gemini-2.5-flash gemini-2.5-flash-lite gemini-2.0-flash-001 gemini-2.0-flash-lite-001; do
    host="${loc}-aiplatform.googleapis.com"; [ "$loc" = global ] && host="aiplatform.googleapis.com"
    code=$(curl -s -o /tmp/m.json -w '%{http_code}' -X POST -H "Authorization: Bearer $T" -H 'Content-Type: application/json' \
      "https://${host}/v1/projects/${P}/locations/${loc}/publishers/google/models/${m}:generateContent" \
      -d '{"contents":[{"role":"user","parts":[{"text":"Say OK"}]}]}')
    echo "${loc} ${m} -> ${code} $(head -c 120 /tmp/m.json | tr '\n' ' ')"
  done
done
