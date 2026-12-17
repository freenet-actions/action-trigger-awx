#!/bin/bash
set -euxo pipefail

# Baut das awxkit-Base-Image nativ fuer eine Architektur, scannt mit Trivy,
# prueft das awx-CLI und pusht per Digest. Mit PUSH=false (Pull Requests)
# endet das Skript nach Scan und Smoke-Test, ohne etwas zu veroeffentlichen.
#
# Erwartet aus dem Workflow:
#   IMAGE_NAME, CONTEXT_DIR, VERSION (awxkit), TITLE, DESCRIPTION, BUILD_DATE,
#   PLATFORM, ARCH, TRIVY_IMAGE, TRIVY_SEVERITY, PUSH,
#   RUNNER_TEMP, GITHUB_SHA, GITHUB_SERVER_URL, GITHUB_REPOSITORY.

: "${IMAGE_NAME:?}"
: "${CONTEXT_DIR:?}"
: "${VERSION:?}"
: "${TITLE:?}"
: "${DESCRIPTION:?}"
: "${BUILD_DATE:?}"
: "${PLATFORM:?}"
: "${ARCH:?}"
: "${TRIVY_IMAGE:?}"
: "${TRIVY_SEVERITY:?}"
: "${PUSH:?}"
: "${RUNNER_TEMP:?}"
: "${GITHUB_SHA:?}"
: "${GITHUB_SERVER_URL:?}"
: "${GITHUB_REPOSITORY:?}"

SOURCE_URL="${GITHUB_SERVER_URL}/${GITHUB_REPOSITORY}"
LICENSES="MIT"
VENDOR="freenet DLS GmbH"

cd "$GITHUB_WORKSPACE/$CONTEXT_DIR"

SCAN_TAG="${IMAGE_NAME}:scan-${ARCH}"

docker buildx build \
  --platform "$PLATFORM" \
  --load \
  --no-cache \
  --provenance false \
  -t "$SCAN_TAG" .

docker run --pull=always --rm \
  -v /var/run/docker.sock:/var/run/docker.sock \
  "$TRIVY_IMAGE" image "$SCAN_TAG" \
  --format=table \
  --ignore-unfixed=true \
  --severity="$TRIVY_SEVERITY" \
  --vuln-type='os,library' \
  --exit-code='1'

# Smoke-Test: ein erfolgreicher Build beweist nicht, dass das CLI startet
# (Abhaengigkeiten, Python-Kompatibilitaet von awxkit devel).
docker run --rm "$SCAN_TAG" awx --help > /dev/null
docker run --rm "$SCAN_TAG" awx --version

if [ "$PUSH" != "true" ]; then
  echo "PUSH=${PUSH}: Build, Scan und Smoke-Test ok, kein Push."
  exit 0
fi

METADATA_FILE="$RUNNER_TEMP/metadata-${ARCH}.json"

docker buildx build \
  --platform "$PLATFORM" \
  --push \
  --no-cache \
  --provenance false \
  --label "org.opencontainers.image.title=${TITLE}" \
  --label "org.opencontainers.image.description=${DESCRIPTION}" \
  --label "org.opencontainers.image.version=${VERSION}" \
  --label "org.opencontainers.image.revision=${GITHUB_SHA}" \
  --label "org.opencontainers.image.source=${SOURCE_URL}" \
  --label "org.opencontainers.image.licenses=${LICENSES}" \
  --label "org.opencontainers.image.vendor=${VENDOR}" \
  --label "org.opencontainers.image.created=${BUILD_DATE}" \
  --output "type=image,name=${IMAGE_NAME},push-by-digest=true,name-canonical=true" \
  --metadata-file "$METADATA_FILE" .

DIGEST=$(jq -r '."containerimage.digest"' "$METADATA_FILE")
if [ -z "$DIGEST" ] || [ "$DIGEST" = "null" ]; then
  echo "Could not extract image digest from $METADATA_FILE" >&2
  cat "$METADATA_FILE" >&2
  exit 1
fi

echo "$DIGEST" > "$RUNNER_TEMP/digest-${ARCH}.txt"
echo "Pushed ${IMAGE_NAME} (${ARCH}) with digest ${DIGEST}"
