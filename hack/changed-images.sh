#!/usr/bin/env bash

# Prints, as a JSON array, the kinds of cluster whose image the changes of
# <head> since its merge base with <base> touch. A kind is a directory
# images/<kind>/ that holds a Dockerfile, and its image changes when a file
# under that directory does. Every kind's image changes when a file they
# all build with does: images/preload.sh, this script or a workflow. With
# no <base>, or one Git doesn't have, such as the zero commit GitHub gives
# for a new branch, every kind is printed.
#
#   hack/changed-images.sh <base> <head>

set -euo pipefail

cd "$(dirname "$0")/.."

if [ $# != 2 ]; then
    echo "Usage: hack/changed-images.sh <base> <head>" >&2
    exit 1
fi
base=$1
head=$2

# The paths every kind's image builds with, as an extended regular
# expression.
SHARED='^(images/preload\.sh|hack/changed-images\.sh|\.github/workflows/.+)$'

kinds=$(
    for dockerfile in images/*/Dockerfile; do
        if [ -f "$dockerfile" ]; then
            basename "$(dirname "$dockerfile")"
        fi
    done
)

if [ -n "$base" ] && git cat-file -e "$base^{commit}" 2> /dev/null \
        && files=$(git diff --name-only "$base...$head"); then
    if grep -Eq "$SHARED" <<< "$files"; then
        changed=$kinds
    else
        changed=$(
            while IFS= read -r kind; do
                if [ -n "$kind" ] && grep -q "^images/$kind/" <<< "$files"; then
                    echo "$kind"
                fi
            done <<< "$kinds"
        )
    fi
else
    changed=$kinds
fi

jq -Rnc '[inputs | select(length > 0)]' <<< "$changed"
