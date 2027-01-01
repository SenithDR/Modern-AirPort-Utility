#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT_DIR="${ROOT_DIR}/standalone/dist"
VERSION="${VERSION:-1.2.0-alpha}"
LDFLAGS="-s -w -X github.com/SenithDR/Modern-AirPort-Utility/standalone/internal/config.Version=${VERSION}"

mkdir -p "${OUT_DIR}"

TARGETS=(
  "linux/amd64"
  "linux/arm64"
  "windows/amd64"
  "windows/arm64"
  "darwin/arm64"
)

cd "${ROOT_DIR}/standalone"

for target in "${TARGETS[@]}"; do
  GOOS="${target%/*}"
  GOARCH="${target#*/}"
  OS_LABEL="${GOOS}"
  if [[ "${GOOS}" == "darwin" ]]; then
    OS_LABEL="macos"
  fi
  EXT=""
  if [[ "${GOOS}" == "windows" ]]; then
    EXT=".exe"
  fi
  OUT_FILE="${OUT_DIR}/tarmac-service-${OS_LABEL}-${GOARCH}${EXT}"
  echo "Building ${OUT_FILE}..."
  CGO_ENABLED=0 GOOS="${GOOS}" GOARCH="${GOARCH}" go build -trimpath -ldflags "${LDFLAGS}" -o "${OUT_FILE}" ./cmd/tarmac-service
done

echo "All standalone binaries built in ${OUT_DIR}"
