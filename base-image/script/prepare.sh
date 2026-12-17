#!/bin/bash
set -euo pipefail

# Setzt Job-Outputs (version/title/description/build_date) fuer den Build des
# awxkit-Base-Images. VERSION traegt die awxkit-Version aus requirements.txt,
# weil sie das inhaltliche Alleinstellungsmerkmal des Images ist.

: "${CONTEXT_DIR:?}"
: "${GITHUB_OUTPUT:?}"
: "${GITHUB_WORKSPACE:?}"

REQ_FILE="$GITHUB_WORKSPACE/$CONTEXT_DIR/requirements.txt"

AWXKIT_VERSION=$(sed -nE 's/^awxkit==([0-9]+\.[0-9]+\.[0-9]+).*$/\1/p' "$REQ_FILE" | head -1)
if [ -z "$AWXKIT_VERSION" ]; then
  echo "Could not parse awxkit version from $REQ_FILE" >&2
  exit 1
fi

TITLE="awxkit Base Image (Debian Trixie)"
DESCRIPTION="Docker image based on python:3.13-slim-trixie for awx-trigger-action with awxkit==${AWXKIT_VERSION}"
BUILD_DATE=$(date -u +%Y-%m-%dT%H:%M:%SZ)

{
  echo "version=${AWXKIT_VERSION}"
  echo "title=${TITLE}"
  echo "description=${DESCRIPTION}"
  echo "build_date=${BUILD_DATE}"
} >> "$GITHUB_OUTPUT"
