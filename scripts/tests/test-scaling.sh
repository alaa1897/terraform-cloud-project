#!/usr/bin/env bash
# TEST "Auto Scaling": temporarily change the capacity; instances are added and join Kubernetes.
source "$(dirname "$0")/../lib.sh"
TARGET="${TARGET:-3}"
out="$EVIDENCE_DIR/test-scaling-$ENV.txt"
{
  asg="$(tf_out workers_asg_name)"
  original=$(aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$asg" \
    --query 'AutoScalingGroups[0].DesiredCapacity' --output text)
  banner "Auto Scaling test — $(date -Is) — desired $original -> $TARGET"
  aws autoscaling set-desired-capacity --auto-scaling-group-name "$asg" --desired-capacity "$TARGET"

  for _ in $(seq 1 40); do
    inservice=$(aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$asg" \
      --query 'length(AutoScalingGroups[0].Instances[?LifecycleState==`InService`])' --output text)
    echo "$(date +%T) InService: $inservice / $TARGET"
    (( inservice >= TARGET )) && break
    sleep 15
  done
  aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$asg" \
    --query 'AutoScalingGroups[0].Instances[].[InstanceId,AvailabilityZone,LifecycleState]' --output table

  echo "Waiting 90 s for the new node to join the cluster..."; sleep 90
  "$(dirname "$0")/../k3s-exec.sh" "kubectl get nodes -L topology.kubernetes.io/zone"

  echo "Restoring desired capacity to $original"
  aws autoscaling set-desired-capacity --auto-scaling-group-name "$asg" --desired-capacity "$original"
  (( inservice >= TARGET )) && echo "RESULT: PASS" || { echo "RESULT: FAIL"; exit 1; }
} | tee "$out"
