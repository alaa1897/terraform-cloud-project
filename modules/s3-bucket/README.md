# Module `s3-bucket` (Learner Lab-safe)

Secure S3 bucket: versioning, AES-256 encryption, all public access blocked, ACLs disabled,
TLS-only bucket policy, lifecycle housekeeping, optional extra policy statements.

## Why the bucket is created by the AWS CLI

The AWS Academy Learner Lab applies a Service Control Policy that **explicitly denies
`s3:GetBucketObjectLockConfiguration`**. The `aws_s3_bucket` resource calls that API on every
read, so creating or refreshing a bucket with it fails with `403 AccessDenied`, even though the
bucket itself gets created.

This module therefore:

1. creates the bucket with `aws s3api create-bucket` from a `terraform_data` resource (idempotent: an existing bucket is adopted);
2. manages every setting with the dedicated resources (`aws_s3_bucket_versioning`, `_server_side_encryption_configuration`, `_public_access_block`, `_ownership_controls`, `_policy`, `_lifecycle_configuration`), none of which calls the denied API;
3. on `terraform destroy`, empties (all versions) and deletes the bucket **only if `force_destroy = true`**. The state bucket uses `false` and is never deleted by Terraform.

On a normal AWS account you would simply use `aws_s3_bucket`; the rest of the module stays identical.

Requirement: the AWS CLI must be available where Terraform runs (it is on GitHub-hosted runners).

## Example

```hcl
module "logs_bucket" {
  source = "../../modules/s3-bucket"

  bucket_name     = "cloud5-dev-logs-123456789012"
  force_destroy   = true # ephemeral environment
  expiration_days = 30
}
```

## Inputs

| Name | Type | Default | Description |
|---|---|---|---|
| `bucket_name` | string | — | Globally unique name |
| `force_destroy` | bool | `false` | Empty + delete on destroy |
| `versioning_enabled` | bool | `true` | Object versioning |
| `noncurrent_version_expiration_days` | number | `90` | Expire old versions |
| `expiration_days` | number | `null` | Expire current objects (logs) |
| `additional_policy_json` | string | `null` | Extra policy statements to merge |

## Outputs

| Name | Description |
|---|---|
| `bucket_name` | Bucket name |
| `bucket_arn` | Bucket ARN |

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->
