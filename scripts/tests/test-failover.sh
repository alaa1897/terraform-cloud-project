#!/usr/bin/env bash
# TEST "Panne": terminate a worker node while sending traffic; the service must stay available
# and the Auto Scaling Group must launch a replacement that joins the cluster on its own.
source "$(dirname "$0")/../lib.sh"
DURATION="${DURATION:-240}"
out="$EVIDENCE_DIR/test-failover-$ENV.txt"
{
  url="$(tf_out app_url)"; asg="$(tf_out workers_asg_name)"
  banner "Failover test — $(date "+%Y-%m-%d %H:%M:%S %Z")"
  echo "Instances before:"
  aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$asg" \
    --query 'AutoScalingGroups[0].Instances[].[InstanceId,AvailabilityZone,LifecycleState,HealthStatus]' --output table

  victim=$(aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$asg" \
    --query 'AutoScalingGroups[0].Instances[?LifecycleState==`InService`]|[0].InstanceId' --output text)

  # Traffic generator: one request every 0.5 s, log status + AZ
  ( end=$(( $(date +%s) + DURATION ))
    while (( $(date +%s) < end )); do
      r=$(curl -s -o /tmp/f.json -w '%{http_code}' --max-time 3 "$url/api/info" || true); r=${r:-000}
      az=$(python3 -c 'import json; print(json.load(open("/tmp/f.json"))["az"])' 2>/dev/null || echo "-")
      echo "$(date +%T) $r $az"
      sleep 0.5
    done ) > /tmp/failover-traffic.log &
  traffic_pid=$!

  sleep 10
  echo; echo "$(date +%T) >>> Terminating worker $victim (simulated instance failure)"
  aws autoscaling terminate-instance-in-auto-scaling-group --instance-id "$victim" \
    --no-should-decrement-desired-capacity --query 'Activity.Description' --output text

  wait "$traffic_pid"

  total=$(wc -l < /tmp/failover-traffic.log | tr -d ' ')
  ok=$(awk '$2=="200"' /tmp/failover-traffic.log | wc -l | tr -d ' ')
  echo; echo "Requests sent: $total — successful: $ok — failed: $(( total - ok ))"
  echo "Availability during the failure: $(python3 -c "print(round(100*$ok/$total,2))") %"
  echo "Non-200 responses (if any):"; awk '$2!="200"' /tmp/failover-traffic.log | head -20

  echo; echo "Instances after (replacement launched by the ASG):"
  aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$asg" \
    --query 'AutoScalingGroups[0].Instances[].[InstanceId,AvailabilityZone,LifecycleState,HealthStatus]' --output table
  echo "Scaling activity:"
  aws autoscaling describe-scaling-activities --auto-scaling-group-name "$asg" --max-items 3 \
    --query 'Activities[].[StartTime,StatusCode,Description]' --output table
  (( ok * 100 / total >= 95 )) && echo "RESULT: PASS (service stayed available)" || { echo "RESULT: FAIL"; exit 1; }
} | tee "$out"
cp /tmp/failover-traffic.log "$EVIDENCE_DIR/test-failover-traffic-$ENV.log"
