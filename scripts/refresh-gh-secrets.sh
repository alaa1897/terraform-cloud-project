#!/usr/bin/env bash
# Push the current AWS Learner Lab session credentials to GitHub Actions secrets.
#
# Why: Learner Lab forbids creating IAM roles, so GitHub OIDC federation is impossible.
# The lab only provides short-lived credentials (access key + secret + session token) that
# expire when the lab session ends. Run this at the start of every lab session.
#
# Prerequisites:
#   - Paste the lab's "AWS Details > AWS CLI" block into ~/.aws/credentials ([default] profile)
#   - GitHub CLI authenticated: gh auth login
#
# Values are piped to gh via stdin so they never appear in the process list or shell history.
set -euo pipefail

PROFILE="${AWS_PROFILE:-default}"
REGION="${AWS_REGION:-us-east-1}"

for cmd in aws gh terraform; do
  command -v "$cmd" >/dev/null || { echo "Missing required command: $cmd" >&2; exit 1; }
done

# Fail fast if the credentials are already expired
aws sts get-caller-identity --profile "$PROFILE" >/dev/null \
  || { echo "Credentials for profile '$PROFILE' are invalid or expired. Refresh them from the lab page." >&2; exit 1; }

for key in aws_access_key_id aws_secret_access_key aws_session_token; do
  value="$(aws configure get "$key" --profile "$PROFILE")"
  [[ -n "$value" ]] || { echo "Missing $key in profile '$PROFILE'" >&2; exit 1; }
  printf '%s' "$value" | gh secret set "$(echo "$key" | tr '[:lower:]' '[:upper:]')"
done

# Non-secret configuration as repository variables
gh variable set AWS_REGION --body "$REGION"
bucket="$(terraform -chdir="$(dirname "$0")/../bootstrap" output -raw state_bucket_name 2>/dev/null || true)"
if [[ -n "$bucket" ]]; then
  gh variable set TF_STATE_BUCKET --body "$bucket"
else
  echo "Warning: bootstrap outputs not found; TF_STATE_BUCKET variable not updated." >&2
fi

echo "GitHub secrets refreshed. They stay valid until this lab session ends."
