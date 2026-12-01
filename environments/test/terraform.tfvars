# test: close to prod but reduced. Applied after PR review + manual approval.
# Non-sensitive values only. Secrets (DB password, cluster token) are generated and stored by AWS.
project_name     = "cloud5"
environment      = "test"
owner            = "aziz"
vpc_cidr         = "10.30.0.0/16"
azs              = ["us-east-1a", "us-east-1b"]
nat_gateway_mode = "single"

server_instance_type = "t3.medium"
instance_type        = "t3.medium"
min_size             = 2
max_size             = 4

db_instance_class        = "db.t3.micro"
db_multi_az              = false
db_backup_retention_days = 3

gitops_repo_url = "https://github.com/alaa1897/terraform-cloud-project.git"
gitops_revision = "main"
