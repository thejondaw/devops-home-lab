#!/usr/bin/env bash
# Bootstrap - one-time AWS account setup (idempotent - safe to re-run)
#
#   1. S3 bucket for Terraform state: devops-lab-tfstate-<account-id>
#   2. Terraform "global" layer: GitHub OIDC role for CI, alerts topic, monthly budget
#   3. GitHub repository variables: AWS_ROLE_ARN, TF_STATE_BUCKET, ADMIN_PRINCIPAL_ARNS
#
# After it the environment is managed only by the Infrastructure workflow (apply / destroy).
# Usage: make bootstrap ALERT_EMAIL=you@example.com
set -euo pipefail
cd "$(dirname "$0")/.."

REGION=us-east-2 # Same as backend.tf of every layer

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
fail() { printf '\033[1;31mError:\033[0m %s\n' "$*" >&2; exit 1; }

for tool in aws terraform gh; do
  command -v "$tool" > /dev/null || fail "$tool is not installed"
done
gh auth status > /dev/null 2>&1 || fail "not logged in to GitHub - run: gh auth login"

step "AWS account"
account=$(aws sts get-caller-identity --query Account --output text) || fail "no AWS credentials - run: aws configure"
caller=$(aws sts get-caller-identity --query Arn --output text)
[[ "$caller" == *":root" ]] && fail "don't use the root user - create an IAM user with AdministratorAccess (see README)"
echo "$caller"

repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
bucket="devops-lab-tfstate-$account"

step "Terraform state bucket: $bucket"
if aws s3api head-bucket --bucket "$bucket" 2> /dev/null; then
  echo "already exists"
else
  aws s3api create-bucket --bucket "$bucket" --region "$REGION" \
    --create-bucket-configuration LocationConstraint="$REGION" > /dev/null
  echo "created"
fi
# Before the first state is written - global layer manages these settings afterwards
aws s3api put-bucket-versioning --bucket "$bucket" --versioning-configuration Status=Enabled
aws s3api put-public-access-block --bucket "$bucket" --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

step "GitHub OIDC subject of $repo"
# Repositories with immutable subject: repo:<owner>@<id>/<repo>@<id>, others: repo:<owner>/<repo>
oidc_prefix=$(gh api "repos/$repo/actions/oidc/customization/sub" --jq '.sub_claim_prefix // empty' 2> /dev/null || true)
oidc_prefix=${oidc_prefix:-repo:$repo}
echo "$oidc_prefix"

# Alerts email - keep the existing subscription on re-run without ALERT_EMAIL
if [[ -z "${ALERT_EMAIL:-}" ]]; then
  ALERT_EMAIL=$(aws sns list-subscriptions-by-topic --region "$REGION" \
    --topic-arn "arn:aws:sns:$REGION:$account:devops-lab-alerts" \
    --query "Subscriptions[?Protocol=='email'].Endpoint | [0]" --output text 2> /dev/null || true)
  [[ "$ALERT_EMAIL" == "None" ]] && ALERT_EMAIL=""
fi
[[ -z "$ALERT_EMAIL" ]] && echo "No ALERT_EMAIL - alarms & budget without email notifications"

step "Terraform global layer (review the plan, then type yes)"
export TF_VAR_state_bucket="$bucket"
export TF_VAR_github_oidc_subject_prefix="$oidc_prefix"
export TF_VAR_alert_email="$ALERT_EMAIL"
terraform -chdir=terraform/live/global init -input=false -reconfigure -backend-config="bucket=$bucket" > /dev/null
terraform -chdir=terraform/live/global apply
role=$(terraform -chdir=terraform/live/global output -raw github_actions_role_arn)

step "GitHub repository variables"
gh variable set AWS_ROLE_ARN --repo "$repo" --body "$role"
gh variable set TF_STATE_BUCKET --repo "$repo" --body "$bucket"
gh variable set ADMIN_PRINCIPAL_ARNS --repo "$repo" --body "[\"$caller\"]" # kubectl access to EKS

step "Done"
[[ -n "$ALERT_EMAIL" ]] && echo "Confirm the subscription in the email from AWS Notifications ($ALERT_EMAIL)"
echo "Start the environment: https://github.com/$repo/actions/workflows/infrastructure.yaml -> Run workflow -> apply"
