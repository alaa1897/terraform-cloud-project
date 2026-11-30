#!/usr/bin/env bash
# Destroy-time hook: empty (all versions + delete markers) and delete the bucket,
# ONLY when FORCE_DESTROY=true. Long-lived buckets (Terraform state) keep FORCE_DESTROY=false
# and are left untouched, which protects them from an accidental `terraform destroy`.
set -euo pipefail

: "${BUCKET:?BUCKET is required}"
: "${REGION:?REGION is required}"

if [[ "${FORCE_DESTROY:-false}" != "true" ]]; then
  echo "force_destroy=false: keeping bucket $BUCKET (remove it manually if really needed)."
  exit 0
fi

if ! aws s3api head-bucket --bucket "$BUCKET" --region "$REGION" 2>/dev/null; then
  echo "Bucket $BUCKET already gone."
  exit 0
fi

echo "Emptying bucket $BUCKET (all object versions and delete markers) ..."
query='{Objects: [Versions[].{Key: Key, VersionId: VersionId}, DeleteMarkers[].{Key: Key, VersionId: VersionId}][], Quiet: `true`}'
while :; do
  batch="$(aws s3api list-object-versions --bucket "$BUCKET" --region "$REGION" \
    --max-items 500 --query "$query" --output json)"
  if ! grep -q '"Key"' <<<"$batch"; then
    break
  fi
  aws s3api delete-objects --bucket "$BUCKET" --region "$REGION" --delete "$batch" >/dev/null
done

aws s3api delete-bucket --bucket "$BUCKET" --region "$REGION"
echo "Bucket $BUCKET deleted."
