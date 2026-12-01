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
  description = "Project prefix used in every resource name."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,14}$", var.project_name))
    error_message = "project_name must be 2-15 chars, lowercase letters, digits and dashes."
  }
}

variable "environment" {
  description = "Target environment."
  type        = string

  validation {
    condition     = contains(["dev", "test", "prod"], var.environment)
    error_message = "environment must be one of dev, test, prod."
  }
}

variable "owner" {
  description = "Owner tag value."
  type        = string
}

variable "vpc_cidr" {
  description = "VPC CIDR. Each environment uses a different, non-overlapping range (allows future peering)."
  type        = string

  validation {
    condition     = try(cidrnetmask(var.vpc_cidr) == "255.255.0.0", false)
    error_message = "vpc_cidr must be a valid /16 (the subnet plan carves /24s out of it)."
  }
}

variable "azs" {
  description = "Availability zones (at least 2)."
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]

  validation {
    condition     = length(var.azs) >= 2
    error_message = "At least 2 availability zones are required for high availability."
  }
}

variable "nat_gateway_mode" {
  description = "\"single\" (one shared NAT, cheap) or \"per_az\" (one NAT per AZ, highly available)."
  type        = string
  default     = "single"
}

variable "create_iam_role" {
  description = "Create a least-privilege node role (regular AWS account). false on Learner Lab (LabInstanceProfile)."
  type        = bool
  default     = false
}

variable "server_instance_type" {
  description = "Instance type of the k3s server."
  type        = string
  default     = "t3.medium"
}

variable "instance_type" {
  description = "Instance type of the worker nodes."
  type        = string
  default     = "t3.medium"
}

variable "min_size" {
  description = "Minimum number of worker nodes (>= 2 for availability)."
  type        = number
  default     = 2
}

variable "max_size" {
  description = "Maximum number of worker nodes."
  type        = number
  default     = 4

  validation {
    condition     = var.max_size >= 2 && var.max_size <= 8
    error_message = "max_size must be between 2 and 8 (Learner Lab instance limits)."
  }
}

variable "db_instance_class" {
  description = "RDS instance class."
  type        = string
  default     = "db.t3.micro"
}

variable "db_multi_az" {
  description = "RDS standby in a second AZ."
  type        = bool
  default     = false
}

variable "db_backup_retention_days" {
  description = "RDS automated backups retention (days)."
  type        = number
  default     = 1
}

variable "k3s_channel" {
  description = "k3s release channel."
  type        = string
  default     = "stable"
}

variable "gitops_repo_url" {
  description = "Git repository watched by ArgoCD (must be readable without credentials)."
  type        = string

  validation {
    condition     = can(regex("^https://", var.gitops_repo_url))
    error_message = "gitops_repo_url must be an https:// URL."
  }
}

variable "gitops_revision" {
  description = "Branch watched by ArgoCD."
  type        = string
  default     = "main"
}
