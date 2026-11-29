{{/*
Common Application settings: finalizer, destination & sync policy
*/}}
{{- define "apps.finalizers" -}}
finalizers:
  # Delete app resources (TargetGroupBinding deregisters pods) before Application itself
  - resources-finalizer.argocd.argoproj.io
{{- end }}

{{- define "apps.destination" -}}
destination:
  server: https://kubernetes.default.svc
  namespace: {{ .Values.namespace }}
{{- end }}

{{- define "apps.syncPolicy" -}}
syncPolicy:
  automated:
    prune: true
    selfHeal: true
  syncOptions:
    - CreateNamespace=true
  # Namespace - Pod Security Standards "restricted"
  managedNamespaceMetadata:
    labels:
      environment: {{ .Values.environment }}
      pod-security.kubernetes.io/enforce: restricted
{{- end }}
