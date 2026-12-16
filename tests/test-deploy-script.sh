#!/usr/bin/env bash
set -euo pipefail

TAG="1111111111111111111111111111111111111111"
OLD_TAG="2222222222222222222222222222222222222222"
REPO="ghcr.io/eghareabuwa-arch/nomad-canary-lab"

export TAG OLD_TAG REPO

# Simulated Nomad responses.
nomad() {
  case "${1:-}:${2:-}" in
    job:run)
      if [[ "$MOCK_CASE" == "command_failed" ]]; then
        echo "Simulated Nomad deployment failure"
        return 1
      fi
      echo "Simulated Nomad rollout completed"
      ;;

    job:inspect)
      local image="$REPO:$TAG"

      if [[ "$MOCK_CASE" == "rolled_back" ]]; then
        image="$REPO:$OLD_TAG"
      fi

      cat <<JSON
{
  "Version": 5,
  "TaskGroups": [{
    "Name": "nginx",
    "Count": 2,
    "Tasks": [{
      "Name": "nginx",
      "Config": {"image": "$image"}
    }]
  }]
}
JSON
      ;;

    job:deployments)
      local status="successful"
      local healthy=2

      if [[ "$MOCK_CASE" == "failed_status" ]]; then
        status="failed"
        healthy=0
      fi

      cat <<JSON
[{
  "JobVersion": 5,
  "Status": "$status",
  "CreateIndex": 100,
  "TaskGroups": {
    "nginx": {"HealthyAllocs": $healthy}
  }
}]
JSON
      ;;

    *)
      echo "Unexpected Nomad command: $*" >&2
      return 1
      ;;
  esac
}

# Simulated Consul responses.
curl() {
  if [[ "$MOCK_CASE" == "insufficient_checks" ]]; then
    echo '[{"Status":"passing"},{"Status":"critical"}]'
  else
    echo '[{"Status":"passing"},{"Status":"passing"}]'
  fi
}

export -f nomad curl

run_test() {
  local scenario="$1"
  local expected="$2"
  local output
  local rc=0

  if output=$(MOCK_CASE="$scenario" \
    bash scripts/deploy-and-verify.sh "$TAG" 2>&1); then
    rc=0
  else
    rc=$?
  fi

  if [[ "$expected" == "success" ]]; then
    if [[ "$rc" -ne 0 ]] ||
       [[ "$output" != *"SUCCESS: Intended deployment verified."* ]]; then
      echo "FAIL: $scenario"
      echo "$output"
      exit 1
    fi
  else
    if [[ "$rc" -eq 0 ]] ||
       [[ "$output" == *"SUCCESS: Intended deployment verified."* ]]; then
      echo "FAIL: $scenario was not rejected correctly"
      echo "$output"
      exit 1
    fi
  fi

  echo "PASS: $scenario (exit code $rc)"
}

run_test success success
run_test command_failed failure
run_test rolled_back failure
run_test failed_status failure
run_test insufficient_checks failure

echo "PASS: All five deployment verification tests passed."
