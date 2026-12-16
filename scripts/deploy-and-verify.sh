#!/usr/bin/env bash
set -euo pipefail

IMAGE_TAG="${1:?Usage: scripts/deploy-and-verify.sh <image-tag>}"
JOB_ID="nomad-canary-demo"
REPO="ghcr.io/eghareabuwa-arch/nomad-canary-lab"
EXPECTED_IMAGE="$REPO:$IMAGE_TAG"

echo "Deploying image: $EXPECTED_IMAGE"

# Submit the job and wait for the rollout result.
if ! nomad job run \
  -var="image_tag=$IMAGE_TAG" \
  nomad/canary.nomad.hcl; then
  echo "FAILED: Nomad deployment did not complete successfully." >&2
  exit 1
fi

# Examine the actual job running in Nomad.
job_json="$(nomad job inspect -json "$JOB_ID")"

actual_image="$(jq -r \
  '.TaskGroups[] | select(.Name == "nginx") |
   .Tasks[] | select(.Name == "nginx") | .Config.image' \
  <<< "$job_json")"

job_version="$(jq -r '.Version' <<< "$job_json")"

desired="$(jq -r \
  '.TaskGroups[] | select(.Name == "nginx") | .Count' \
  <<< "$job_json")"

if [[ "$actual_image" != "$EXPECTED_IMAGE" ]]; then
  echo "FAILED: Requested image is not the deployed image." >&2
  echo "Expected: $EXPECTED_IMAGE" >&2
  echo "Actual:   $actual_image" >&2
  exit 1
fi

# Verify the deployment associated with this job version.
deployments="$(nomad job deployments -json "$JOB_ID")"

deployment="$(jq -c --argjson v "$job_version" '
  [.[] | select(.JobVersion == $v)] |
  if length == 0 then
    null
  else
    max_by(.CreateIndex // 0)
  end
' <<< "$deployments")"

status="$(jq -r '.Status // "missing"' <<< "$deployment")"

healthy="$(jq -r \
  '.TaskGroups.nginx.HealthyAllocs // 0' \
  <<< "$deployment")"

if [[ "$status" != "successful" ]] ||
   (( healthy != desired )); then
  echo "FAILED: Deployment status or allocation health is incorrect." >&2
  echo "Status: $status; Healthy: $healthy/$desired" >&2
  exit 1
fi

# Confirm Consul reports enough passing health checks.
checks="$(curl -fsS \
  "http://127.0.0.1:8500/v1/health/checks/$JOB_ID")"

passing="$(jq \
  '[.[] | select(.Status == "passing")] | length' \
  <<< "$checks")"

if (( passing < desired )); then
  echo "FAILED: Only $passing of $desired required health checks are passing." >&2
  exit 1
fi

echo "SUCCESS: Intended deployment verified."
echo "Job version: $job_version"
echo "Image: $actual_image"
echo "Healthy allocations: $healthy/$desired"
echo "Passing Consul checks: $passing"
