provider "aws" {
  region = var.aws_region

  # Every resource automatically gets Project / Environment / Owner / ManagedBy tags.
  default_tags {
    tags = local.common_tags
  }
}
