data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id

  # AWS accounts that deliver ALB access logs, per region (regions available in Learner Lab).
  elb_log_delivery_account = {
    "us-east-1" = "127311923021"
    "us-west-2" = "797873946194"
  }

  logs_bucket_name    = "${var.name_prefix}-logs-${local.account_id}"
  backups_bucket_name = "${var.name_prefix}-backups-${local.account_id}"
}

# Allow the regional ELB account to write ALB access logs under alb/.
data "aws_iam_policy_document" "alb_logs" {
  statement {
    sid       = "AllowAlbAccessLogs"
    actions   = ["s3:PutObject"]
    resources = ["arn:aws:s3:::${local.logs_bucket_name}/alb/AWSLogs/${local.account_id}/*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:aws:iam::${local.elb_log_delivery_account[data.aws_region.current.region]}:root"]
    }
  }
}

# Logs: ALB access logs (alb/) and Loki log chunks (loki/).
module "logs_bucket" {
  source = "../s3-bucket"

  bucket_name                        = local.logs_bucket_name
  force_destroy                      = var.force_destroy
  versioning_enabled                 = false
  noncurrent_version_expiration_days = 1
  expiration_days                    = var.log_retention_days
  additional_policy_json             = data.aws_iam_policy_document.alb_logs.json
}

# Backups: k3s etcd snapshots (etcd/). Versioned so a snapshot cannot be silently overwritten.
module "backups_bucket" {
  source = "../s3-bucket"

  bucket_name                        = local.backups_bucket_name
  force_destroy                      = var.force_destroy
  versioning_enabled                 = true
  noncurrent_version_expiration_days = 7
  expiration_days                    = var.backup_retention_days
}
