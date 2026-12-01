variable "name_prefix" {
  description = "Prefix for resource names (<project>-<environment>). Max 20 chars (ALB/TG name limit 32)."
  type        = string

  validation {
    condition     = length(var.name_prefix) <= 20
    error_message = "name_prefix must be 20 characters or less (ALB and target group names are limited to 32)."
  }
}

variable "vpc_id" {
  description = "VPC of the target group."
  type        = string
}

variable "public_subnet_ids" {
  description = "Public subnets (one per AZ) hosting the ALB."
  type        = list(string)

  validation {
    condition     = length(var.public_subnet_ids) >= 2
    error_message = "An ALB requires subnets in at least 2 availability zones."
  }
}

variable "alb_sg_id" {
  description = "Security group of the ALB."
  type        = string
}

variable "target_port" {
  description = "Port on the nodes receiving the traffic (Traefik NodePort)."
  type        = number
  default     = 30080
}

variable "health_check_path" {
  description = "HTTP path checked on every node (routed by Traefik to the application)."
  type        = string
  default     = "/healthz"
}

variable "access_logs_bucket" {
  description = "Bucket receiving ALB access logs under alb/. null disables access logs."
  type        = string
  default     = null
}

variable "deletion_protection" {
  description = "Protect the ALB against deletion (prod)."
  type        = bool
  default     = false
}
