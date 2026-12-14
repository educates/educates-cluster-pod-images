#!/bin/bash

# Builds the kagent cluster pod image on the base cluster pod image for the
# host's platform, and pushes it to the registry of the Educates local
# cluster, or by its digest alone for a manifest list made from several
# builds, each on a host of its platform.
#
# The images the pod preloads are pulled with Docker for each platform built
# and saved, a list preload/<list>.txt into preload/<os>-<arch>/<list>.tar,
# which Git ignores, once, or again when the list changes, as ../preload.sh
# does.
#
#   IMAGE             the image to build, by default
#                     localhost:5001/cluster-pool/kagent-cluster-pod:latest;
#                     with PUSH=digest, its repository alone, with no tag
#   BASE_IMAGE        the base cluster pod image it builds on, by default
#                     the Dockerfile's, the one the operator repository
#                     publishes; localhost:5001/cluster-pool/base-cluster-pod:latest
#                     names a local build of it
#   TARGET_PLATFORMS  the platforms to build for, separated by commas, by
#                     default the Docker server's alone; name more, such as
#                     linux/amd64,linux/arm64, only to build for them all
#   BUILDER           the buildx builder, by default the current Docker
#                     context's, which builds into Docker's own image store;
#                     PUSH=digest needs one of the docker-container driver,
#                     as docker buildx create makes
#   PUSH              1, the default, to push the image once built; 0 to
#                     build it without pushing; digest to push it to the
#                     repository by its digest alone, with no tag, and write
#                     that digest to DIGEST_FILE
#   DIGEST_FILE       with PUSH=digest, the file the pushed image's digest is
#                     written to

set -euo pipefail

cd "$(dirname "$0")"

IMAGE=${IMAGE:-localhost:5001/cluster-pool/kagent-cluster-pod:latest}
BASE_IMAGE=${BASE_IMAGE:-}
TARGET_PLATFORMS=${TARGET_PLATFORMS:-$(docker version --format '{{.Server.Os}}/{{.Server.Arch}}')}
BUILDER=${BUILDER:-$(docker context show)}
PUSH=${PUSH:-1}

case "$PUSH" in
    0 | 1) ;;
    digest)
        [ -n "${DIGEST_FILE:-}" ] || { echo "ERROR: PUSH=digest needs DIGEST_FILE." >&2; exit 1; }
        case "${IMAGE##*/}" in
            *:*) echo "ERROR: with PUSH=digest, IMAGE names a repository, with no tag: $IMAGE" >&2; exit 1 ;;
        esac
        ;;
    *) echo "ERROR: PUSH is 1, 0 or digest, not $PUSH." >&2; exit 1 ;;
esac

. ../preload.sh
preload_all "$TARGET_PLATFORMS"

# The arguments every build takes, BASE_IMAGE among them only when it is
# set, so that otherwise the Dockerfile's default names the base image.
set -- --builder "$BUILDER" --platform "$TARGET_PLATFORMS"
if [ -n "$BASE_IMAGE" ]; then
    set -- "$@" --build-arg BASE_IMAGE="$BASE_IMAGE"
fi

if [ "$PUSH" = digest ]; then
    metadata=$(mktemp)
    trap 'rm -f "$metadata"' EXIT
    docker buildx build "$@" \
        --output "type=image,name=$IMAGE,push-by-digest=true,name-canonical=true,push=true" \
        --metadata-file "$metadata" .
    digest=$(jq -r '."containerimage.digest"' "$metadata")
    [ -n "$digest" ] && [ "$digest" != null ] || { echo "ERROR: the build reported no digest." >&2; exit 1; }
    echo "Pushed $IMAGE@$digest."
    echo "$digest" > "$DIGEST_FILE"
    exit 0
fi

docker buildx build "$@" --tag "$IMAGE" --load .

if [ "$PUSH" = 1 ]; then
    docker push "$IMAGE"
fi
