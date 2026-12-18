#!/bin/bash

set -e

# Kodi only picks up the PATH of the container engine add-ons after a restart, add them so building works right after installing one of them
export PATH="$PATH:/storage/.kodi/addons/service.system.docker/bin"
export PATH="$PATH:/storage/.kodi/addons/service.system.podman/bin"

# Figure out which build is needed based on LibreELEC platform data
if [ "$PLATFORM_ARCH" = "armv7l" ]; then
  BUILD_FLAVOR="arm"
  BUILD_ARCH="arm"
elif [ "$PLATFORM_ARCH" = "aarch64" ]; then
  BUILD_FLAVOR="arm"
  BUILD_ARCH="arm64"
elif [ "$PLATFORM_ARCH" = "x86_64" ]; then
  BUILD_FLAVOR="amd64"
  BUILD_ARCH="amd64"
  # Without X11 (non-legacy Generic) VAAPI needs libva-drm, which the AppImage lacks, so Moonlight is built from source
  if [ "$LIBREELEC_DEVICE" = "Generic" ]; then
    BUILD_FLAVOR="amd64-gbm"
  fi
fi

# Use specific platform for Raspberry Pi builds, override the default ARM flavor
if [ "$PLATFORM" = "rpi" ]; then
  BUILD_FLAVOR="rpi"
fi

LOCAL_PATH=${TMP_PATH:-/tmp/moonlight-qt/${BUILD_PLATFORM}/}

if [ ! -f "Dockerfile.${BUILD_FLAVOR}" ]; then
  echo "Sorry, LibreELEC platform ${PLATFORM_ARCH} currently not supported!"
  exit 1
else
  echo "Building ${PLATFORM_ARCH} with ${BUILD_FLAVOR} using arch ${BUILD_ARCH}..."
fi

# Prefer Docker, fall back to Podman when Docker is not installed
if command -v docker > /dev/null 2>&1; then
  CONTAINER_ENGINE="docker"
elif command -v podman > /dev/null 2>&1; then
  CONTAINER_ENGINE="podman"
else
  echo "No container engine found, please install the Docker or Podman add-on from the LibreELEC repository"
  exit 1
fi
echo "Using container engine ${CONTAINER_ENGINE}"

# Clean up
"$CONTAINER_ENGINE" rm --force moonlight-qt &> /dev/null || true
"$CONTAINER_ENGINE" rmi --force moonlight-qt &> /dev/null || true

# Build, --compress (gzip the build context) is a Docker-only option, Podman reads the build context from disk directly
BUILD_OPTIONS=()
if [ "$CONTAINER_ENGINE" = "docker" ]; then
  BUILD_OPTIONS+=(--compress)
fi
"$CONTAINER_ENGINE" build --pull --file "./Dockerfile.${BUILD_FLAVOR}" "${BUILD_OPTIONS[@]}" --tag moonlight-qt --platform "linux/${BUILD_ARCH}" .

# Run and get files
mkdir -p "$LOCAL_PATH"
"$CONTAINER_ENGINE" run --rm --name moonlight-qt --volume "$LOCAL_PATH":/tmp/moonlight-qt moonlight-qt

# Clean up
"$CONTAINER_ENGINE" rmi --force moonlight-qt &> /dev/null || true
