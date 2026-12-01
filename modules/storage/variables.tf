variable "name_prefix" {
  description = "Prefix for resource names (<project>-<environment>)."
  type        = string
}

variable "force_destroy" {
  description = "Empty and delete the buckets on destroy (ephemeral environments)."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Days before logs (ALB access logs, Loki chunks) expire."
  type        = number
  default     = 30
}

variable "backup_retention_days" {
  description = "Days before backups (etcd snapshots) expire."
  type        = number
  default     = 14
}
