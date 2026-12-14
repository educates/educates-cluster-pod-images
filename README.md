# Educates cluster pod images

The cluster pod images of the kinds of cluster that the
[cluster-pool Educates operator](https://github.com/educates/cluster-pool-educates-operator)
serves. A cluster pod runs one kind cluster for one Educates session: the
operator creates the pod from its cluster pool's template, and the pool's
cluster pod image turns what the pod is given into a kind cluster of its
kind of cluster, with what that kind of cluster installs. Each kind of
cluster has its image here, built on the operator's base cluster pod
image, and GitHub Actions publish each to GHCR.

| Kind of cluster | Directory | Published at |
| --- | --- | --- |
| kagent | [`images/kagent/`](images/kagent/README.md) | `ghcr.io/educates/educates-cluster-pod-images/kagent` |

## What is here

| Path | What it is |
| --- | --- |
| `images/<kind>/` | A kind of cluster's image: its Dockerfile, its `build.sh` and `check.sh`, the lists of images it preloads, and a README that says what it adds to the base image and how to build and check it |
| `images/preload.sh` | What the images' `build.sh` share: pulling the images a cluster pod preloads and saving them for each platform |
| `hack/cluster-pod/` | Scripts that run a cluster pod image as the operator runs one, a copy of the operator's, as [its README](hack/cluster-pod/README.md) says |
| `hack/changed-images.sh` | Prints which images a range of commits changes, for the workflows |
| `.github/workflows/` | The CI and Release workflows |

## The base image

Every image builds on the base cluster pod image that the operator
repository publishes at
`ghcr.io/educates/cluster-pool-educates-operator/base-cluster-pod`, which
its Dockerfile names in the build argument `BASE_IMAGE`. The base image
keeps the
[cluster pod image contract](https://github.com/educates/cluster-pool-educates-operator/blob/main/docs/cluster-pod-image-contract.md)
and installs nothing. The Dockerfiles name a released version of it,
`v0.1.0`, published with the operator's release of that version. A later
release is named by a commit here that changes `BASE_IMAGE`, and the push
of that commit to `main` publishes `:main` of each image it changes.

A local build can name instead a base image of your own, built with the
operator's `images/base-cluster-pod/build.sh` and pushed to the Educates
local cluster's registry:

```sh
BASE_IMAGE=localhost:5001/cluster-pool/base-cluster-pod:latest images/kagent/build.sh
```

## Publishing

GitHub Actions build each image for `linux/amd64` and `linux/arm64`, each
natively, on a runner of its architecture, `ubuntu-latest` and
`ubuntu-24.04-arm`, with no emulation. Each build frees disk space on its
runner first, since an image with its preloads outgrows what a runner
leaves free, and runs the image's `build.sh`.

| Event | Workflow | What it does |
| --- | --- | --- |
| A pull request | CI | Builds each image the pull request changes, and pushes nothing |
| A push to `main` | Release | Publishes `:main` of each image the push changes |
| A tag `<kind>/vX.Y.Z` | Release | Publishes that kind's image as `vX.Y.Z` and `:latest` |
| A manual run on `main` | Release | Rebuilds `:main` of the kind named in its `kind` input, or of every kind when it is empty |

An image changes when a file in its directory does, and every image
changes when `images/preload.sh`, `hack/changed-images.sh` or a workflow
does. Release pushes each platform's image by its digest alone, then
merges the two digests into one manifest list, tags it, and checks that it
holds both platforms. Images go to
`ghcr.io/<owner>/educates-cluster-pod-images/<kind>`, the owner being this
repository's, lowercased.

A manual run rebuilds an image whose own files didn't change, such as to
take a new build of an image it preloads by a moving tag, as the kagent
image preloads `ghcr.io/astral-sh/uv:latest`:

```sh
gh workflow run release.yaml --ref main --field kind=kagent
```

To release version 1.0.0 of the kagent image:

```sh
git tag kagent/v1.0.0
git push origin kagent/v1.0.0
```

## Adding another kind of cluster

The operator's
[cluster pod image contract](https://github.com/educates/cluster-pool-educates-operator/blob/main/docs/cluster-pod-image-contract.md)
says what an image for a kind of cluster may add to the base image: install
hooks, preloaded images and a kind configuration. Here, a kind of cluster
is a directory `images/<kind>/` that holds a Dockerfile. The workflows find
it by that Dockerfile, so a new kind needs no change to them.

1. Name the kind with lowercase letters, digits and hyphens. The name is
   the directory's, the last part of the image's name in GHCR, and the
   prefix of its release tags.
2. Write `images/<kind>/Dockerfile`, starting from the base image as the
   kagent image's does, and adding what the contract allows:

   ```dockerfile
   ARG BASE_IMAGE=ghcr.io/educates/cluster-pool-educates-operator/base-cluster-pod:v0.1.0

   FROM ${BASE_IMAGE}
   ```

3. List the images it preloads, if any, one reference a line, in
   `images/<kind>/preload/<list>.txt`, and have Git ignore the archives
   `build.sh` saves, as `images/kagent/.gitignore` does.
4. Write `images/<kind>/build.sh`, starting from the kagent image's, which
   sources `images/preload.sh`. The workflows run it with these variables,
   so it must take them as the kagent image's does: `IMAGE`,
   `TARGET_PLATFORMS`, one platform, `BUILDER`, `PUSH`, `0` or `digest`,
   and `DIGEST_FILE`. `BASE_IMAGE` is for local builds.
5. Check the image on a cluster with
   [`hack/cluster-pod/`](hack/cluster-pod/README.md): its `check.sh ready`
   case checks the contract, and a `check.sh` of the kind's own, as the
   kagent image's, checks what the kind installs.
6. Write `images/<kind>/README.md`: what the image adds to the base image,
   how to build and check it, and the settings a pool passes it.
7. Add the kind to the table at the top of this README.

Its first publish, from the push to `main` that adds it, creates its
package in GHCR, `educates-cluster-pod-images/<kind>`. Make sure the
package is public, so that a cluster pulls the image with no credentials.
