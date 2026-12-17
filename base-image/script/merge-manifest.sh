#!/bin/bash
set -euxo pipefail

# Merged die per-Arch gepushten Digests zu einem Multi-Arch-Manifest, setzt
# Tags <GITHUB_RUN_NUMBER + RUN_NUMBER_OFFSET> + latest und schreibt OCI-Annotations auf die
# Index-Ebene. Erwartet aus dem Workflow: IMAGE_NAME, VERSION, TITLE,
# DESCRIPTION, BUILD_DATE, DIGEST_DIR, RUN_NUMBER_OFFSET, GITHUB_RUN_NUMBER, GITHUB_SHA,
# GITHUB_SERVER_URL, GITHUB_REPOSITORY.

: "${IMAGE_NAME:?}"
: "${VERSION:?}"
: "${TITLE:?}"
: "${DESCRIPTION:?}"
: "${BUILD_DATE:?}"
: "${DIGEST_DIR:?}"
: "${RUN_NUMBER_OFFSET:?}"
: "${GITHUB_RUN_NUMBER:?}"
: "${GITHUB_SHA:?}"
: "${GITHUB_SERVER_URL:?}"
: "${GITHUB_REPOSITORY:?}"

SOURCE_URL="${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}"
LICENSES="MIT"
VENDOR="freenet DLS GmbH"

# Fortlaufende Nummer: setzt die Zaehlung aus container-base-images (bis 296) fort.
IMAGE_TAG=$((GITHUB_RUN_NUMBER + RUN_NUMBER_OFFSET))

DIGEST_AMD64=$(cat "$DIGEST_DIR"/digest-amd64*/digest-amd64.txt)
DIGEST_ARM64=$(cat "$DIGEST_DIR"/digest-arm64*/digest-arm64.txt)

if [ -z "$DIGEST_AMD64" ] || [ -z "$DIGEST_ARM64" ]; then
  echo "Missing digest(s): amd64='$DIGEST_AMD64' arm64='$DIGEST_ARM64'" >&2
  exit 1
fi

docker buildx imagetools create \
  --annotation "index:org.opencontainers.image.title=${TITLE}" \
  --annotation "index:org.opencontainers.image.description=${DESCRIPTION}" \
  --annotation "index:org.opencontainers.image.version=${VERSION}" \
  --annotation "index:org.opencontainers.image.revision=${GITHUB_SHA}" \
  --annotation "index:org.opencontainers.image.source=${SOURCE_URL}" \
  --annotation "index:org.opencontainers.image.licenses=${LICENSES}" \
  --annotation "index:org.opencontainers.image.vendor=${VENDOR}" \
  --annotation "index:org.opencontainers.image.created=${BUILD_DATE}" \
  -t "${IMAGE_NAME}:${IMAGE_TAG}" \
  -t "${IMAGE_NAME}:latest" \
  "${IMAGE_NAME}@${DIGEST_AMD64}" \
  "${IMAGE_NAME}@${DIGEST_ARM64}"

docker buildx imagetools inspect "${IMAGE_NAME}:${IMAGE_TAG}"

echo "Alles i.O."
