#!/usr/bin/env bash
# Shared helpers for the scripts: read Terraform outputs of the selected environment.
set -euo pipefail

ENV="${ENV:-dev}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_DIR="$ROOT/environments/$ENV"
export AWS_DEFAULT_REGION="${AWS_REGION:-us-east-1}"
EVIDENCE_DIR="$ROOT/docs/evidence"
mkdir -p "$EVIDENCE_DIR"

tf_out() { terraform -chdir="$ENV_DIR" output -raw "$1"; }

banner() { printf '\n==== %s ====\n' "$*"; }
