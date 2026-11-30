#!/usr/bin/env bash
# Verify that no billable resources remain after `terraform destroy`.
# Exits 1 if anything is still running, so it can be used in CI or in `make down`.
# The output of this script is the evidence for the "Destruction" test in the report.
set -uo pipefail

REGION="${AWS_REGION:-us-east-1}"
found=0

check() {
  local label="$1"; shift
  local result
  result="$("$@" --region "$REGION" --output text 2>/dev/null)"
  if [[ -n "$result" && "$result" != "None" ]]; then
    echo "[STILL RUNNING] $label:"
    echo "$result" | sed 's/^/    /'
    found=1
  else
    echo "[ok] no $label"
  fi
}

echo "Checking billable resources in $REGION ..."
check "EC2 instances (running/pending)" aws ec2 describe-instances \
  --filters Name=instance-state-name,Values=pending,running \
  --query 'Reservations[].Instances[].[InstanceId,InstanceType,Tags[?Key==`Name`]|[0].Value]'
check "NAT gateways" aws ec2 describe-nat-gateways \
  --filter Name=state,Values=pending,available --query 'NatGateways[].NatGatewayId'
check "Elastic IPs" aws ec2 describe-addresses --query 'Addresses[].PublicIp'
check "load balancers" aws elbv2 describe-load-balancers --query 'LoadBalancers[].LoadBalancerName'
check "RDS instances" aws rds describe-db-instances --query 'DBInstances[].DBInstanceIdentifier'
check "unattached EBS volumes" aws ec2 describe-volumes \
  --filters Name=status,Values=available --query 'Volumes[].VolumeId'

if [[ $found -eq 0 ]]; then
  echo "All clear: nothing billable left running (state bucket and ECR are kept on purpose)."
else
  echo "Some resources are still running — investigate before ending the lab session!" >&2
fi
exit $found
