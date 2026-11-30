#!/usr/bin/env bash
# Starts MCP Toolbox for Databases on port 5000 with tools.yaml.
set -euo pipefail
source "$HOME/.betty.env"
VERSION="${TOOLBOX_VERSION:-v0.18.0}"
if [ ! -x ./toolbox ]; then
  curl -sSfL -o toolbox "https://storage.googleapis.com/genai-toolbox/${VERSION}/linux/amd64/toolbox"
  chmod +x toolbox
fi
./toolbox --tools-file tools.yaml --port 5000
