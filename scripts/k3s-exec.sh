#!/usr/bin/env bash
# Run a shell command on the k3s server through AWS SSM (no SSH, no open port) and print its output.
#   ENV=dev ./scripts/k3s-exec.sh "kubectl get nodes -o wide"
source "$(dirname "$0")/lib.sh"

cmd="${1:?usage: k3s-exec.sh '<command>'}"
instance_id="$(tf_out k3s_server_instance_id)"

payload=$(python3 -c 'import json,sys; print(json.dumps({"commands": ["export KUBECONFIG=/etc/rancher/k3s/k3s.yaml PATH=$PATH:/usr/local/bin:/snap/bin", sys.argv[1]]}))' "$cmd")

command_id=$(aws ssm send-command --instance-ids "$instance_id" --document-name AWS-RunShellScript \
  --parameters "$payload" --query Command.CommandId --output text)

for _ in $(seq 1 60); do
  status=$(aws ssm get-command-invocation --command-id "$command_id" --instance-id "$instance_id" \
    --query Status --output text 2>/dev/null || echo Pending)
  case "$status" in
    Success|Failed|Cancelled|TimedOut) break ;;
  esac
  sleep 2
done

aws ssm get-command-invocation --command-id "$command_id" --instance-id "$instance_id" \
  --query StandardOutputContent --output text
err=$(aws ssm get-command-invocation --command-id "$command_id" --instance-id "$instance_id" \
  --query StandardErrorContent --output text)
[[ -n "$err" && "$err" != "None" ]] && echo "$err" >&2
[[ "$status" == "Success" ]]
