config {
  call_module_type = "local"
}

# Bundled ruleset: naming, typed variables, documented variables/outputs, unused declarations, pinned versions.
plugin "terraform" {
  enabled = true
  preset  = "all"
}

# Optional AWS-specific rules (invalid instance types, etc.).
# Uncomment and pin to the latest release from https://github.com/terraform-linters/tflint-ruleset-aws/releases
# plugin "aws" {
#   enabled = true
#   version = "X.Y.Z"
#   source  = "github.com/terraform-linters/tflint-ruleset-aws"
# }
