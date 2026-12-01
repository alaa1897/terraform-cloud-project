#!/usr/bin/env bash
# Print the generated admin password of ArgoCD or Grafana (read inside the cluster via SSM).
#   ./scripts/passwords.sh argocd | grafana
case "${1:-}" in
  argocd)  "$(dirname "$0")/k3s-exec.sh" "kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo" ;;
  grafana) "$(dirname "$0")/k3s-exec.sh" "kubectl -n monitoring get secret kube-prometheus-stack-grafana -o jsonpath='{.data.admin-password}' | base64 -d; echo" ;;
  *) echo "usage: $0 argocd|grafana" >&2; exit 1 ;;
esac
