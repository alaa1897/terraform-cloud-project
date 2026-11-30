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
