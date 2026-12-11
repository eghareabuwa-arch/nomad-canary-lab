#!/usr/bin/env bash
set -Eeuo pipefail

cd "$(dirname "$0")/.."

# Safety: only run against the local sandbox.
case "${NOMAD_ADDR:-http://127.0.0.1:4646}" in
  http://127.0.0.1:4646|http://localhost:4646) ;;
  *) echo "ERROR: Only local Nomad lab allowed"; exit 1 ;;
esac

case "${CONSUL_HTTP_ADDR:-http://127.0.0.1:8500}" in
  http://127.0.0.1:8500|http://localhost:8500) ;;
  *) echo "ERROR: Only local Consul lab allowed"; exit 1 ;;
esac

for tool in docker nomad consul curl jq; do
  command -v "$tool" >/dev/null || {
    echo "ERROR: Missing prerequisite: $tool"
    exit 1
  }
done

docker info >/dev/null
nomad node status | grep -q ready
consul members >/dev/null

run_id="$(date +%s)-$$"
job_id="nomad-canary-repro-$run_id"
stable_tag="repro-stable-$run_id"
broken_tag="repro-broken-$run_id"
repo="ghcr.io/eghareabuwa-arch/nomad-canary-lab"

spec="$(mktemp --suffix=.nomad.hcl)"
log="$(mktemp)"
trap 'rm -f "$spec" "$log"' EXIT

# Keep the original Nomad job unchanged.
sed "s/nomad-canary-demo/$job_id/g" \
  nomad/canary.nomad.hcl > "$spec"

echo "=== Building healthy Version 1 ==="
docker build -f app/Dockerfile \
  -t "$repo:$stable_tag" .

echo "=== Deploying healthy baseline ==="
nomad job validate -var="image_tag=$stable_tag" "$spec"
nomad job run -var="image_tag=$stable_tag" "$spec"

echo "=== Building deliberately broken Version 2 ==="
docker build \
  --build-arg BASE_IMAGE="$repo:$stable_tag" \
  -t "$repo:$broken_tag" \
  -f - . <<'DOCKERFILE'
ARG BASE_IMAGE
FROM ${BASE_IMAGE}
COPY experiments/broken-health/nginx.conf /etc/nginx/conf.d/default.conf
DOCKERFILE

echo "=== Testing automatic rollback ==="
start=$(date +%s)

if nomad job run -var="image_tag=$broken_tag" \
    "$spec" >"$log" 2>&1; then
  echo "FAIL: Broken deployment unexpectedly succeeded"
  cat "$log"
  exit 1
fi

echo "Broken deployment correctly reported failure."

echo "=== Verifying automatic recovery ==="
recovered=false

for i in $(seq 1 90); do
  image=$(nomad job inspect -json "$job_id" |
    jq -r '.TaskGroups[0].Tasks[0].Config.image')

  if [[ "$image" == "$repo:$stable_tag" ]] &&
     curl -fsS "http://127.0.0.1:8500/v1/health/checks/$job_id" |
       jq -e 'any(.[]; .Status == "passing")' >/dev/null; then
    recovered=true
    break
  fi

  sleep 2
done

nomad job status "$job_id"
nomad job history "$job_id"

if [[ "$recovered" != true ]]; then
  echo "FAIL: Stable application recovery not verified"
  exit 1
fi

end=$(date +%s)

echo "PASS: Automatic rollback verified"
echo "Elapsed experiment time: $((end-start)) seconds"
echo "Evidence job: $job_id"
echo "Cleanup command: nomad job stop -purge $job_id"
