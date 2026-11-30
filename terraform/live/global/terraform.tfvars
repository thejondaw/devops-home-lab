# Set - AWS Region
region = "us-east-2"

# Set - S3 Bucket - Terraform State
state_bucket = "devops-lab-tfstate-544910c4"

# Set - GitHub repository allowed to assume CI role - OIDC subject prefix with immutable IDs
# Source: gh api repos/thejondaw/devops-lab/actions/oidc/customization/sub -> sub_claim_prefix
github_oidc_subject_prefix = "repo:thejondaw@142529123/devops-lab@1477273239"

# Set - Alerts & Budget email (empty = no email subscription & no budget)
alert_email = ""

# Set - Monthly Budget (USD)
budget_limit = "150"
