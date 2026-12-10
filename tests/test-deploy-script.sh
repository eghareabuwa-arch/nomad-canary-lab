#!/usr/bin/env bash
set -euo pipefail

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

cat > "$tmp/nomad" <<'MOCK'
#!/usr/bin/env bash
if [[ "${MOCK_NOMAD_EXIT:-0}" != "0" ]]; then
  echo "Simulated Nomad deployment failure"
  exit 1
fi
echo "Simulated Nomad deployment success"
MOCK

chmod +x "$tmp/nomad"

echo "Testing successful deployment..."
PATH="$tmp:$PATH" MOCK_NOMAD_EXIT=0 \
  ./scripts/deploy-and-verify.sh stable

echo "Testing failed deployment..."
if PATH="$tmp:$PATH" MOCK_NOMAD_EXIT=1 \
  ./scripts/deploy-and-verify.sh broken; then
  echo "ERROR: Failed deployment was reported as successful"
  exit 1
fi

echo "PASS: Both success and failure were detected correctly."
