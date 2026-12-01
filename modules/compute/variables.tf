variable "name_prefix" {
  description = "Prefix for resource names (<project>-<environment>)."
  type        = string
}

variable "app_subnet_ids" {
  description = "Private application subnets (one per AZ). The server goes in the first one, workers are spread over all."
  type        = list(string)

  validation {
    condition     = length(var.app_subnet_ids) >= 2
    error_message = "At least 2 application subnets (2 AZs) are required."
  }
}

variable "nodes_sg_id" {
  description = "Security group of the Kubernetes nodes."
  type        = string
}

variable "instance_profile_name" {
  description = "IAM instance profile of the nodes (Learner Lab: LabInstanceProfile)."
  type        = string
}

variable "server_instance_type" {
  description = "Instance type of the k3s server (control plane + etcd + ArgoCD)."
  type        = string
  default     = "t3.medium"
}

variable "instance_type" {
  description = "Instance type of the worker nodes."
  type        = string
  default     = "t3.medium"

  validation {
    condition     = can(regex("^[a-z][a-z0-9]*\\.[a-z0-9]+$", var.instance_type))
    error_message = "instance_type must look like t3.medium."
  }
}

variable "min_size" {
  description = "Minimum number of worker nodes."
  type        = number
  default     = 2

  validation {
    condition     = var.min_size >= 2
    error_message = "At least 2 workers are required to survive the loss of one instance."
  }
}

variable "max_size" {
  description = "Maximum number of worker nodes."
  type        = number
  default     = 4
}

variable "desired_capacity" {
  description = "Initial number of worker nodes (null = min_size)."
  type        = number
  default     = null
}

variable "cpu_target_percent" {
  description = "Target average CPU of the worker group (target-tracking scaling policy)."
  type        = number
  default     = 60
}

variable "root_volume_size" {
  description = "Root volume size (GiB) of every node."
  type        = number
  default     = 30
}

variable "target_group_arns" {
  description = "ALB target groups the workers register into."
  type        = list(string)
}

variable "k3s_channel" {
  description = "k3s release channel (stable, latest, or a minor such as v1.31)."
  type        = string
  default     = "stable"
}

variable "node_port" {
  description = "NodePort of the Traefik ingress (must match the ALB target group port)."
  type        = number
  default     = 30080
}

variable "backup_bucket" {
  description = "Bucket receiving the etcd snapshots (etcd/)."
  type        = string
}

variable "db_host" {
  description = "Database endpoint."
  type        = string
}

variable "db_port" {
  description = "Database port."
  type        = number
}

variable "db_name" {
  description = "Database name."
  type        = string
}

variable "db_secret_arn" {
  description = "Secrets Manager secret (managed by RDS) holding the DB master credentials."
  type        = string
}

variable "gitops_repo_url" {
  description = "Git repository watched by ArgoCD."
  type        = string
}

variable "gitops_revision" {
  description = "Branch / tag watched by ArgoCD."
  type        = string
  default     = "main"
}

variable "gitops_path" {
  description = "Folder of the ArgoCD Applications (app-of-apps)."
  type        = string
  default     = "gitops/apps"
}
