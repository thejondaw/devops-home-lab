# Shared by EVERY unit: backend, AWS provider, common inputs
# Unit path: global | <environment>/<layer>

locals {
  path        = path_relative_to_include()
  environment = split("/", local.path)[0] # global | prod
  component   = basename(local.path)      # global | network | eks | ...
  region      = "us-east-2"

  # Mocks when dependency NOT applied yet (plan on empty env) or already gone (destroy). NEVER apply
  mock_commands = ["init", "validate", "plan", "destroy"]
}

# Units run from .terragrunt-cache. "//" copies WHOLE terraform/ - "../../../modules" still resolves
terraform {
  source = "${get_parent_terragrunt_dir()}/..//live/${local.path}"
}

# Bucket NOT in Git - account ID in name. Set by make bootstrap / repo variable
remote_state {
  backend = "s3"

  generate = {
    path      = "backend_generated.tf"
    if_exists = "overwrite_terragrunt"
  }

  config = {
    bucket = get_env("TF_STATE_BUCKET")
    # Keys same as before Terragrunt - NO state migration
    key          = local.path == "global" ? "global/terraform.tfstate" : "${local.path}.tfstate"
    region       = local.region
    encrypt      = true
    use_lockfile = true
  }
}

generate "provider" {
  path      = "provider_generated.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<-EOF
    provider "aws" {
      region = "${local.region}"

      default_tags {
        tags = {
          Project     = "devops-home-lab"
          Environment = "${local.environment}"
          Component   = "${local.component}"
          ManagedBy   = "terraform"
        }
      }
    }
  EOF
}

# Unused by a unit = ignored (TF_VAR_*)
inputs = {
  region      = local.region
  environment = local.environment
}
