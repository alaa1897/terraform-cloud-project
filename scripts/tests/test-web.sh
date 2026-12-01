#!/usr/bin/env bash
# TEST "Accès Web": the ALB URL serves the application.
source "$(dirname "$0")/../lib.sh"
out="$EVIDENCE_DIR/test-web-$ENV.txt"
{
  url="$(tf_out app_url)"
  banner "Web access test — $(date "+%Y-%m-%d %H:%M:%S %Z") — $url"
  code=$(curl -s -o /tmp/page.html -w '%{http_code}' --max-time 10 "$url/")
  echo "HTTP status: $code"
  grep -o '<h1>[^<]*</h1>' /tmp/page.html || true
  curl -s --max-time 10 "$url/api/info" | python3 -m json.tool
  [[ "$code" == "200" ]] && echo "RESULT: PASS" || { echo "RESULT: FAIL"; exit 1; }
} | tee "$out"
