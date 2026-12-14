#!/bin/bash

# Builds the kagent cluster pod image on the base cluster pod image for the
# host's platform, and pushes it to the registry of the Educates local
# cluster.
#
# The images the pod preloads are pulled with Docker for each platform built
# and saved, a list preload/<list>.txt into preload/<os>-<arch>/<list>.tar,
# which Git ignores, once, or again when the list changes, as ../preload.sh
# does.
#
#   IMAGE             the image to build, by default
#                     localhost:5001/cluster-pool/kagent-cluster-pod:latest
#   BASE_IMAGE        the base cluster pod image it builds on, by default
#                     the Dockerfile's, the one the operator repository
#                     publishes; localhost:5001/cluster-pool/base-cluster-pod:latest
#                     names a local build of it
#   TARGET_PLATFORMS  the platforms to build for, separated by commas, by
#                     default the Docker server's alone; name more, such as
#                     linux/amd64,linux/arm64, only to build for them all
#   BUILDER           the buildx builder, by default the current Docker
#                     context's, which builds into Docker's own image store
#   PUSH              0 to build without pushing

set -euo pipefail

cd "$(dirname "$0")"

IMAGE=${IMAGE:-localhost:5001/cluster-pool/kagent-cluster-pod:latest}
BASE_IMAGE=${BASE_IMAGE:-}
TARGET_PLATFORMS=${TARGET_PLATFORMS:-$(docker version --format '{{.Server.Os}}/{{.Server.Arch}}')}
BUILDER=${BUILDER:-$(docker context show)}
PUSH=${PUSH:-1}

. ../preload.sh
preload_all "$TARGET_PLATFORMS"

# The arguments every build takes, BASE_IMAGE among them only when it is
# set, so that otherwise the Dockerfile's default names the base image.
set -- --builder "$BUILDER" --platform "$TARGET_PLATFORMS"
if [ -n "$BASE_IMAGE" ]; then
    set -- "$@" --build-arg BASE_IMAGE="$BASE_IMAGE"
fi

docker buildx build "$@" --tag "$IMAGE" --load .

if [ "$PUSH" = 1 ]; then
    docker push "$IMAGE"
fi
