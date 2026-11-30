# Set - AWS Region
region = "us-east-2"

# Alerts & Budget email - not in Git: make bootstrap ALERT_EMAIL=<email> (TF_VAR_alert_email)
# State bucket & GitHub OIDC subject - set by make bootstrap (TF_VAR_state_bucket, TF_VAR_github_oidc_subject_prefix)

# Set - Monthly Budget (USD)
budget_limit = "150"
