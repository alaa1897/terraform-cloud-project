variable "aws_region" {
  description = "AWS region. AWS Academy Learner Lab only allows us-east-1 and us-west-2."
  type        = string
  default     = "us-east-1"

  validation {
    condition     = contains(["us-east-1", "us-west-2"], var.aws_region)
    error_message = "Learner Lab only allows us-east-1 or us-west-2."
  }
}

variable "project_name" {
  description = "Project prefix used in every resource name (<project>-<env>-<resource>)."
  type        = string
  default     = "cloud5"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,14}$", var.project_name))
    error_message = "project_name must be 2-15 chars, lowercase letters, digits and dashes, starting with a letter."
  }
}

variable "owner" {
  description = "Owner tag value (person or team responsible for the resources)."
  type        = string
  default     = "aziz"
}

variable "app_repositories" {
  description = "Names of the ECR repositories to create for application images (prefixed with project_name)."
  type        = set(string)
  default     = ["app"]
}

variable "noncurrent_state_retention_days" {
  description = "How long old versions of state files are kept before expiring."
  type        = number
  default     = 90

  validation {
    condition     = var.noncurrent_state_retention_days >= 7
    error_message = "Keep old state versions at least 7 days so a bad apply can be rolled back."
  }
}

variable "ecr_images_to_keep" {
  description = "Number of most recent images kept per ECR repository (older ones are expired)."
  type        = number
  default     = 20
}
