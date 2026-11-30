data "aws_caller_identity" "current" {}

locals {
  # Bucket names are global: suffix with the account ID to guarantee uniqueness.
  state_bucket_name = "${var.project_name}-tfstate-${data.aws_caller_identity.current.account_id}"

  common_tags = {
    Project     = var.project_name
    Environment = "shared"
    Owner       = var.owner
    ManagedBy   = "Terraform"
    Layer       = "bootstrap"
  }
}

# -----------------------------------------------------------------------------
# Terraform remote state bucket (shared by dev / test / prod, one key per env)
# Learner Lab-safe module: see modules/s3-bucket/README.md and ADR-010.
# force_destroy = false -> `terraform destroy` never deletes the state bucket.
# -----------------------------------------------------------------------------
module "state_bucket" {
  source = "../modules/s3-bucket"

  bucket_name                        = local.state_bucket_name
  force_destroy                      = false
  versioning_enabled                 = true
  noncurrent_version_expiration_days = var.noncurrent_state_retention_days
}

# The first attempt used aws_s3_bucket, which the Learner Lab SCP breaks (403 on
# GetBucketObjectLockConfiguration). Forget that resource WITHOUT deleting the bucket;
# the module above adopts the existing bucket.
removed {
  from = aws_s3_bucket.state

  lifecycle {
    destroy = false
  }
}

# -----------------------------------------------------------------------------
# ECR repositories for application images (kept across daily destroy/apply)
# -----------------------------------------------------------------------------
resource "aws_ecr_repository" "app" {
  for_each = var.app_repositories

  name                 = "${var.project_name}-${each.key}"
  image_tag_mutability = "IMMUTABLE" # a tag (git SHA) always points to the same image

  image_scanning_configuration {
    scan_on_push = true
  }

  encryption_configuration {
    encryption_type = "AES256"
  }
}

resource "aws_ecr_lifecycle_policy" "app" {
  for_each = aws_ecr_repository.app

  repository = each.value.name

  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "Keep only the last ${var.ecr_images_to_keep} images"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = var.ecr_images_to_keep
      }
      action = { type = "expire" }
    }]
  })
}
