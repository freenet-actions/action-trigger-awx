#!/bin/bash
set -euo pipefail

# Setzt Job-Outputs (version/title/description/build_date) fuer den Build des
# awxkit-Base-Images. VERSION ist die awxkit-Version, die das Dockerfile aus dem
# gepinnten ansible/awx-devel-Commit bildet (24.6.2.dev0+g<commit[:12]>, wie
# awx --version), weil sie das inhaltliche Alleinstellungsmerkmal des Images ist.

: "${CONTEXT_DIR:?}"
: "${GITHUB_OUTPUT:?}"
: "${GITHUB_WORKSPACE:?}"

DOCKERFILE="$GITHUB_WORKSPACE/$CONTEXT_DIR/Dockerfile"

AWX_COMMIT=$(sed -nE 's/^ARG AWX_COMMIT=([0-9a-f]{40})$/\1/p' "$DOCKERFILE" | head -1)
if [ -z "$AWX_COMMIT" ]; then
  echo "Could not parse AWX_COMMIT from $DOCKERFILE" >&2
  exit 1
fi
AWXKIT_VERSION="24.6.2.dev0+g${AWX_COMMIT:0:12}"

TITLE="awxkit Base Image (Debian Trixie)"
DESCRIPTION="Docker image based on python:3.13-slim-trixie for awx-trigger-action with awxkit from ansible/awx devel@${AWX_COMMIT:0:12}"
BUILD_DATE=$(date -u +%Y-%m-%dT%H:%M:%SZ)

{
  echo "version=${AWXKIT_VERSION}"
  echo "title=${TITLE}"
  echo "description=${DESCRIPTION}"
  echo "build_date=${BUILD_DATE}"
} >> "$GITHUB_OUTPUT"
