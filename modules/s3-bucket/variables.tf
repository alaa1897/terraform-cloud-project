variable "bucket_name" {
  description = "Globally unique bucket name."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9.-]{1,61}[a-z0-9]$", var.bucket_name))
    error_message = "bucket_name must be 3-63 chars: lowercase letters, digits, dots and dashes."
  }
}

variable "force_destroy" {
  description = "true = empty and delete the bucket on destroy (ephemeral buckets). false = keep it (state bucket)."
  type        = bool
  default     = false
}

variable "versioning_enabled" {
  description = "Enable object versioning."
  type        = bool
  default     = true
}

variable "noncurrent_version_expiration_days" {
  description = "Days after which old object versions are deleted (only when versioning is enabled)."
  type        = number
  default     = 90

  validation {
    condition     = var.noncurrent_version_expiration_days >= 1
    error_message = "noncurrent_version_expiration_days must be at least 1."
  }
}

variable "expiration_days" {
  description = "Delete current objects after this many days (logs). null = never expire."
  type        = number
  default     = null
}

variable "additional_policy_json" {
  description = "Extra bucket policy statements (JSON policy document) merged with the TLS-only policy, e.g. log delivery."
  type        = string
  default     = null
}
