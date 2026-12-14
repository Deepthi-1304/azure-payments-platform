#!/usr/bin/env bash
# Usage: ./scripts/smoke-test.sh http://<ingress-ip>
set -euo pipefail
BASE="${1:?usage: smoke-test.sh <base-url>}"
KEY="smoke-$(date +%s)"
BODY='{"from_account":"A-1","to_account":"B-2","amount_cents":2500,"currency":"CAD"}'
post() { curl -s -i -X POST "$BASE/payments" -H 'content-type: application/json' -H "Idempotency-Key: $KEY" -d "$1"; }
echo "health:";  curl -fsS "$BASE/health"; echo
echo "ready:";   curl -fsS "$BASE/ready"; echo
echo "first POST (expect 201):";  post "$BODY" | head -1
echo "replay (expect 200 + Idempotent-Replay):"; post "$BODY" | grep -iE '^HTTP|idempotent-replay'
echo "same key, different body (expect 409):"; post '{"from_account":"A-1","to_account":"B-2","amount_cents":1,"currency":"CAD"}' | head -1
