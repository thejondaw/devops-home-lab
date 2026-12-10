# Local ONLY: git daemon serving working-tree snapshot to ArgoCD in k3d (ansible/local.yml) - NO push to GitHub needed
FROM alpine:3.25.0@sha256:69447917796609cfd4bc55d0e4989e311549510ca3c5ee4eb768e25dce5f78bc

# safe.directory: mounted repo owned by host user (rootless Docker) - read-only mirror, trusted
RUN apk add --no-cache git-daemon \
    && adduser -D -u 10001 git \
    && git config --system --add safe.directory '*'

USER 10001
EXPOSE 9418
HEALTHCHECK --interval=5s --timeout=3s CMD ["git", "ls-remote", "git://127.0.0.1/devops-home-lab.git", "HEAD"]

ENTRYPOINT ["git", "daemon", "--reuseaddr", "--export-all", "--base-path=/git", "/git"]
