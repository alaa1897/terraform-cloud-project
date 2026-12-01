#!/usr/bin/env bash
# Run every runtime test in order; evidence goes to docs/evidence/.
set -uo pipefail
dir="$(dirname "$0")"
for t in test-web test-distribution test-db-security test-scaling test-failover; do
  "$dir/$t.sh" || echo ">>> $t FAILED"
done
echo; echo "Evidence files:"; ls -1 "$dir/../../docs/evidence/"
