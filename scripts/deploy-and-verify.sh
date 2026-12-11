#!/usr/bin/env bash
set -euo pipefail

IMAGE_TAG="${1:?Usage: scripts/deploy-and-verify.sh <image-tag>}"

echo "Deploying Docker image tag: $IMAGE_TAG"

nomad job run \
  -var="image_tag=$IMAGE_TAG" \
  nomad/canary.nomad.hcl

echo "SUCCESS: Nomad deployment completed."
