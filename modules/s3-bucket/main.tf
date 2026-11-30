data "aws_region" "current" {}

locals {
  bucket_arn = "arn:aws:s3:::${var.bucket_name}"
}

# -----------------------------------------------------------------------------
# The bucket itself is created by the AWS CLI, NOT by aws_s3_bucket:
# the Learner Lab SCP explicitly denies s3:GetBucketObjectLockConfiguration, which the
# aws_s3_bucket resource calls on every read (create, plan, refresh) -> 403.
# Every other setting below uses dedicated resources that never call that API.
# See docs/decisions.md (ADR-010).
# -----------------------------------------------------------------------------
resource "terraform_data" "bucket" {
  input = {
    name          = var.bucket_name
    region        = data.aws_region.current.region
    force_destroy = var.force_destroy
  }

  provisioner "local-exec" {
    command = "bash ${path.module}/scripts/create-bucket.sh"
    environment = {
      BUCKET = self.input.name
      REGION = self.input.region
    }
  }

  provisioner "local-exec" {
    when    = destroy
    command = "bash ${path.module}/scripts/delete-bucket.sh"
    environment = {
      BUCKET        = self.input.name
      REGION        = self.input.region
      FORCE_DESTROY = tostring(self.input.force_destroy)
    }
  }
}

resource "aws_s3_bucket_ownership_controls" "this" {
  bucket = terraform_data.bucket.output.name

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket = terraform_data.bucket.output.name

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "this" {
  bucket = terraform_data.bucket.output.name

  versioning_configuration {
    status = var.versioning_enabled ? "Enabled" : "Suspended"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = terraform_data.bucket.output.name

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "this" {
  bucket = terraform_data.bucket.output.name

  rule {
    id     = "housekeeping"
    status = "Enabled"

    filter {}

    abort_incomplete_multipart_upload {
      days_after_initiation = 7
    }

    noncurrent_version_expiration {
      noncurrent_days = var.noncurrent_version_expiration_days
    }

    dynamic "expiration" {
      for_each = var.expiration_days == null ? [] : [var.expiration_days]
      content {
        days = expiration.value
      }
    }
  }

  depends_on = [aws_s3_bucket_versioning.this]
}

# TLS-only access, merged with optional extra statements.
data "aws_iam_policy_document" "this" {
  source_policy_documents = var.additional_policy_json == null ? [] : [var.additional_policy_json]

  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"
    actions = ["s3:*"]

    resources = [
      local.bucket_arn,
      "${local.bucket_arn}/*",
    ]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "this" {
  bucket = terraform_data.bucket.output.name
  policy = data.aws_iam_policy_document.this.json

  depends_on = [aws_s3_bucket_public_access_block.this]
}
