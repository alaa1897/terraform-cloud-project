# Partial backend configuration: the bucket name contains the AWS account ID, so it is
# supplied at init time instead of being hard-coded:
#   terraform init -backend-config="bucket=$(terraform -chdir=../../bootstrap output -raw state_bucket_name)"
# (`make init ENV=prod` does this for you; CI uses the TF_STATE_BUCKET repository variable.)
#
# - key: one state file per environment (dev/test/prod never share state)
# - use_lockfile: S3-native locking, no concurrent applies on the same environment
terraform {
  backend "s3" {
    key          = "prod/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
