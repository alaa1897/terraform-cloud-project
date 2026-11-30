# prod: highly available sizing. Applied ONLY from main, after mandatory manual approval.
# Non-sensitive values only. Secrets (DB password...) are generated and stored by AWS, never here.
project_name     = "cloud5"
environment      = "prod"
owner            = "aziz"
vpc_cidr         = "10.40.0.0/16"
azs              = ["us-east-1a", "us-east-1b"]
nat_gateway_mode = "per_az"
