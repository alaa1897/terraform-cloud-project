#!/usr/bin/env bash
# TEST "Répartition": repeated requests are served by several pods, nodes and availability zones.
source "$(dirname "$0")/../lib.sh"
N="${N:-40}"
out="$EVIDENCE_DIR/test-distribution-$ENV.txt"
{
  url="$(tf_out app_url)"
  banner "Load distribution test — $N requests — $(date "+%Y-%m-%d %H:%M:%S %Z")"
  for _ in $(seq 1 "$N"); do
    curl -s --max-time 5 "$url/api/info" \
      | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d["az"], d["instance_id"], d["pod"])' \
      || echo "error error error"
  done > /tmp/distribution.txt
  echo "Requests per availability zone:";  awk '{print $1}' /tmp/distribution.txt | sort | uniq -c
  echo "Requests per EC2 instance:";      awk '{print $2}' /tmp/distribution.txt | sort | uniq -c
  echo "Requests per pod:";               awk '{print $3}' /tmp/distribution.txt | sort | uniq -c
  azs=$(awk '{print $1}' /tmp/distribution.txt | sort -u | wc -l | tr -d ' ')
  pods=$(awk '{print $3}' /tmp/distribution.txt | sort -u | wc -l | tr -d ' ')
  echo "Distinct AZs: $azs — distinct pods: $pods"
  (( azs >= 2 && pods >= 2 )) && echo "RESULT: PASS" || { echo "RESULT: FAIL"; exit 1; }
} | tee "$out"
