#!/usr/bin/env bash
# Wait until the application answers through the ALB (k3s boot + ArgoCD sync take ~5-8 minutes).
source "$(dirname "$0")/lib.sh"

url="$(tf_out app_url)"
echo "Waiting for $url/healthz (k3s install, ArgoCD sync, image pull)..."
start=$(date +%s)
until curl -fsS --max-time 5 "$url/healthz" >/dev/null 2>&1; do
  elapsed=$(( $(date +%s) - start ))
  if (( elapsed > 1200 )); then
    echo "Timed out after 20 min. Debug: make k3s CMD='kubectl get pods -A' / make k3s CMD='tail -50 /var/log/k3s-bootstrap.log'" >&2
    exit 1
  fi
  printf '.'; sleep 15
done
echo
echo "Application is up after $(( $(date +%s) - start ))s:"
echo "  App     : $url"
echo "  ArgoCD  : $url/argocd   (admin / make argocd-password)"
echo "  Grafana : $url/grafana  (admin / make grafana-password)"
