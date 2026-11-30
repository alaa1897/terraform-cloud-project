terraform {
  # 1.10+ is required for S3-native state locking (use_lockfile) used by the environments.
  required_version = ">= 1.10.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Bootstrap state is intentionally LOCAL (chicken-and-egg: the backend bucket does not exist yet).
  # It holds no secrets and only two long-lived resources. See docs/decisions.md (ADR-003).
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = local.common_tags
  }
}
