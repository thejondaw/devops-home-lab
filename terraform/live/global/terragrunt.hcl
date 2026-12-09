# CI role, alerts, budget. ONLY make bootstrap applies it - CI role lives here
include "root" {
  path = find_in_parent_folders("root.hcl")
}

# alert_email, github_oidc_subject_prefix - TF_VAR_* from make bootstrap
inputs = {
  state_bucket = get_env("TF_STATE_BUCKET")
}
