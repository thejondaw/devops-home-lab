# Empty = module defaults
thresholds = {
  app_min_running_pods = 4 # 2 api + 2 web (HPA minReplicas in Helm values)
  db_max_connections   = 80
}
