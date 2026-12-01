variable "name_prefix" {
  description = "Prefix for resource names (<project>-<environment>)."
  type        = string
}

variable "db_subnet_ids" {
  description = "Isolated DB subnets (at least 2 AZs) for the DB subnet group."
  type        = list(string)

  validation {
    condition     = length(var.db_subnet_ids) >= 2
    error_message = "RDS needs subnets in at least 2 availability zones."
  }
}

variable "db_sg_id" {
  description = "Security group of the database (accepts 5432 from the nodes only)."
  type        = string
}

variable "instance_class" {
  description = "RDS instance class."
  type        = string
  default     = "db.t3.micro"

  validation {
    condition     = can(regex("^db\\.", var.instance_class))
    error_message = "instance_class must be an RDS class such as db.t3.micro."
  }
}

variable "engine_version" {
  description = "PostgreSQL major version (the latest minor version is selected by AWS)."
  type        = string
  default     = "16"
}

variable "allocated_storage" {
  description = "Initial storage in GiB."
  type        = number
  default     = 20

  validation {
    condition     = var.allocated_storage >= 20
    error_message = "gp3 storage for RDS starts at 20 GiB."
  }
}

variable "max_allocated_storage" {
  description = "Storage autoscaling ceiling in GiB."
  type        = number
  default     = 50
}

variable "db_name" {
  description = "Name of the application database."
  type        = string
  default     = "appdb"
}

variable "master_username" {
  description = "Master user name. The password is generated and stored by AWS Secrets Manager."
  type        = string
  default     = "appadmin"
}

variable "multi_az" {
  description = "Synchronous standby in a second AZ (prod)."
  type        = bool
  default     = false
}

variable "backup_retention_days" {
  description = "Automated backup retention in days."
  type        = number
  default     = 1

  validation {
    condition     = var.backup_retention_days >= 1 && var.backup_retention_days <= 35
    error_message = "backup_retention_days must be between 1 and 35."
  }
}

variable "deletion_protection" {
  description = "Refuse deletion of the instance (prod)."
  type        = bool
  default     = false
}

variable "skip_final_snapshot" {
  description = "Skip the final snapshot on destroy (ephemeral dev/test environments)."
  type        = bool
  default     = true
}
