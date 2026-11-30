#!/usr/bin/env bash
# Create an S3 bucket if it does not exist yet (idempotent).
# Used instead of the aws_s3_bucket resource because the Learner Lab SCP denies
# s3:GetBucketObjectLockConfiguration, which that resource calls on every read.
set -euo pipefail

: "${BUCKET:?BUCKET is required}"
: "${REGION:?REGION is required}"

if aws s3api head-bucket --bucket "$BUCKET" --region "$REGION" 2>/dev/null; then
  echo "Bucket $BUCKET already exists — adopting it."
  exit 0
fi

echo "Creating bucket $BUCKET in $REGION ..."
if [[ "$REGION" == "us-east-1" ]]; then
  aws s3api create-bucket --bucket "$BUCKET" --region "$REGION" >/dev/null
else
  aws s3api create-bucket --bucket "$BUCKET" --region "$REGION" \
    --create-bucket-configuration "LocationConstraint=$REGION" >/dev/null
fi

aws s3api wait bucket-exists --bucket "$BUCKET" --region "$REGION"
echo "Bucket $BUCKET created."
