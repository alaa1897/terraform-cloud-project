variable "name_prefix" {
  description = "Prefix for resource names, normally <project>-<environment> (e.g. cloud5-dev)."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,30}$", var.name_prefix))
    error_message = "name_prefix must be lowercase letters, digits and dashes, starting with a letter."
  }
}

variable "vpc_cidr" {
  description = "CIDR block of the VPC (e.g. 10.20.0.0/16)."
  type        = string

  validation {
    condition     = try(cidrnetmask(var.vpc_cidr) != "" && tonumber(split("/", var.vpc_cidr)[1]) <= 20, false)
    error_message = "vpc_cidr must be a valid IPv4 CIDR of size /20 or larger."
  }
}

variable "azs" {
  description = "Availability zones to spread the subnets over (at least 2 for high availability)."
  type        = list(string)

  validation {
    condition     = length(var.azs) >= 2 && length(var.azs) == length(distinct(var.azs))
    error_message = "Provide at least 2 distinct availability zones."
  }
}

variable "public_subnet_cidrs" {
  description = "One CIDR per AZ for the public subnets (ALB, NAT gateways). Same order as azs."
  type        = list(string)

  validation {
    condition     = alltrue([for c in var.public_subnet_cidrs : can(cidrnetmask(c))])
    error_message = "Every public subnet CIDR must be a valid IPv4 CIDR."
  }

  validation {
    condition     = length(var.public_subnet_cidrs) == length(var.azs)
    error_message = "public_subnet_cidrs must have exactly one CIDR per AZ."
  }
}

variable "app_subnet_cidrs" {
  description = "One CIDR per AZ for the private application subnets (Kubernetes nodes). Same order as azs."
  type        = list(string)

  validation {
    condition     = alltrue([for c in var.app_subnet_cidrs : can(cidrnetmask(c))])
    error_message = "Every app subnet CIDR must be a valid IPv4 CIDR."
  }

  validation {
    condition     = length(var.app_subnet_cidrs) == length(var.azs)
    error_message = "app_subnet_cidrs must have exactly one CIDR per AZ."
  }
}

variable "db_subnet_cidrs" {
  description = "One CIDR per AZ for the isolated database subnets (no Internet route). Same order as azs."
  type        = list(string)

  validation {
    condition     = alltrue([for c in var.db_subnet_cidrs : can(cidrnetmask(c))])
    error_message = "Every DB subnet CIDR must be a valid IPv4 CIDR."
  }

  validation {
    condition     = length(var.db_subnet_cidrs) == length(var.azs)
    error_message = "db_subnet_cidrs must have exactly one CIDR per AZ."
  }
}

variable "nat_gateway_mode" {
  description = <<-EOT
    Egress strategy for the private app subnets:
      "single" = one NAT gateway shared by all AZs (cheap, for dev/test; an AZ failure cuts egress)
      "per_az" = one NAT gateway per AZ (highly available, for prod; costs N times more)
  EOT
  type        = string
  default     = "single"

  validation {
    condition     = contains(["single", "per_az"], var.nat_gateway_mode)
    error_message = "nat_gateway_mode must be \"single\" or \"per_az\"."
  }
}

variable "enable_s3_gateway_endpoint" {
  description = "Create a (free) S3 gateway endpoint so S3 traffic (Loki chunks, etcd snapshots, logs) bypasses the NAT."
  type        = bool
  default     = true
}

variable "flow_logs_bucket_arn" {
  description = "ARN of an S3 bucket receiving VPC flow logs. null disables flow logs."
  type        = string
  default     = null
}
