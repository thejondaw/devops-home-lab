# Who can assume which CI role, account guardrails. Mocked AWS - "terraform test" in terraform/live/global

mock_provider "aws" {}

variables {
  region                     = "us-east-2"
  state_bucket               = "state"
  github_oidc_subject_prefix = "repo:owner@1/repo@2"
}

run "apply_role_only_from_environments" {
  command = plan

  assert {
    condition     = one([for c in data.aws_iam_policy_document.ci_trust["apply"].statement[0].condition : c if c.variable == "token.actions.githubusercontent.com:sub"]).test == "StringEquals"
    error_message = "Apply role trust must be exact - NO wildcards."
  }

  assert {
    condition = toset(one([for c in data.aws_iam_policy_document.ci_trust["apply"].statement[0].condition : c if c.variable == "token.actions.githubusercontent.com:sub"]).values) == toset([
      "repo:owner@1/repo@2:environment:prod",
      "repo:owner@1/repo@2:environment:nightly",
    ])
    error_message = "Apply role ONLY for prod (reviewers) & nightly (develop) environments."
  }
}

run "plan_and_audit_not_admin" {
  command = plan

  assert {
    condition     = alltrue([for k, v in aws_iam_role_policy_attachment.ci : !endswith(v.policy_arn, "/AdministratorAccess") if !startswith(k, "apply/")])
    error_message = "ONLY apply role may be admin."
  }

  assert {
    condition     = toset(one([for c in data.aws_iam_policy_document.ci_trust["audit"].statement[0].condition : c if c.variable == "token.actions.githubusercontent.com:sub"]).values) == toset(["repo:owner@1/repo@2:ref:refs/heads/develop"])
    error_message = "Audit role ONLY from default branch."
  }

  assert {
    condition     = length(aws_iam_role_policy_attachment.ci) == 4
    error_message = "Expected 4 policy attachments: apply 1, plan 1, audit 2."
  }
}

run "account_s3_never_public" {
  command = plan

  assert {
    condition = alltrue([
      aws_s3_account_public_access_block.this.block_public_acls,
      aws_s3_account_public_access_block.this.block_public_policy,
      aws_s3_account_public_access_block.this.ignore_public_acls,
      aws_s3_account_public_access_block.this.restrict_public_buckets,
    ])
    error_message = "ALL 4 account-level S3 Block Public Access settings must be on."
  }
}

