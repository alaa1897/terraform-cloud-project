variable "name_prefix" {
  description = "Prefix for resource names (<project>-<environment>)."
  type        = string
}

variable "vpc_id" {
  description = "ID of the VPC hosting the security groups."
  type        = string
}

variable "node_port" {
  description = "NodePort on the Kubernetes nodes that receives traffic from the ALB (Traefik ingress)."
  type        = number
  default     = 30080

  validation {
    condition     = var.node_port >= 30000 && var.node_port <= 32767
    error_message = "node_port must be in the Kubernetes NodePort range 30000-32767."
  }
}

variable "db_port" {
  description = "Database port (PostgreSQL)."
  type        = number
  default     = 5432
}

variable "allowed_http_cidrs" {
  description = "CIDR blocks allowed to reach the ALB. Public web app => 0.0.0.0/0."
  type        = list(string)
  default     = ["0.0.0.0/0"]

  validation {
    condition     = alltrue([for c in var.allowed_http_cidrs : can(cidrnetmask(c))])
    error_message = "Every entry must be a valid IPv4 CIDR."
  }
}

variable "enable_https" {
  description = "Open port 443 on the ALB security group (only useful with an HTTPS listener and a certificate)."
  type        = bool
  default     = false
}

variable "create_iam_role" {
  description = <<-EOT
    true  = create a least-privilege IAM role + instance profile for the nodes (regular AWS account).
    false = reuse an existing instance profile (AWS Academy Learner Lab forbids creating IAM roles).
  EOT
  type        = bool
  default     = false
}

variable "existing_instance_profile_name" {
  description = "Instance profile used when create_iam_role = false (Learner Lab: LabInstanceProfile)."
  type        = string
  default     = "LabInstanceProfile"
}

variable "bucket_arns" {
  description = "S3 bucket ARNs the nodes may read/write (etcd snapshots, Loki chunks). Used only when create_iam_role = true."
  type        = list(string)
  default     = []
}
