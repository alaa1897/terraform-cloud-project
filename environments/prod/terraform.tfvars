# prod: highly available sizing. Applied ONLY from main, after mandatory manual approval.
# Non-sensitive values only. Secrets (DB password, cluster token) are generated and stored by AWS.
project_name     = "cloud5"
environment      = "prod"
owner            = "aziz"
vpc_cidr         = "10.40.0.0/16"
azs              = ["us-east-1a", "us-east-1b"]
nat_gateway_mode = "per_az"

server_instance_type = "t3.medium"
instance_type        = "t3.medium"
min_size             = 2
max_size             = 6

db_instance_class        = "db.t3.small"
db_multi_az              = true
db_backup_retention_days = 7

gitops_repo_url = "https://github.com/alaa1897/terraform-cloud-project.git"
gitops_revision = "main"
