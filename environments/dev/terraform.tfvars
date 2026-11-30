# dev: minimal sizing, deployed automatically on merge to main.
# Non-sensitive values only. Secrets (DB password...) are generated and stored by AWS, never here.
project_name     = "cloud5"
environment      = "dev"
owner            = "aziz"
vpc_cidr         = "10.20.0.0/16"
azs              = ["us-east-1a", "us-east-1b"]
nat_gateway_mode = "single"
