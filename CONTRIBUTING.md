# Contributing

How code gets from an idea to production in this repository.

## Branches

| Branch        | Lives            | Purpose                                                    | Created from | Merged into          |
| ------------- | ---------------- | ---------------------------------------------------------- | ------------ | -------------------- |
| `main`        | forever          | Production. Every commit is a released version             | -            | -                    |
| `develop`     | forever          | Integration. Next release is assembled here                | `main`       | -                    |
| `feature/*`   | days             | New functionality, refactoring, infra changes              | `develop`    | `develop` (squash)   |
| `fix/*`       | days             | Bug fix that can wait for the next release                 | `develop`    | `develop` (squash)   |
| `release/x.y.z` | until release  | Release stabilization: only fixes, no new features         | `develop`    | `main` (merge commit) |
| `hotfix/x.y.z`  | hours          | Urgent production fix                                      | `main`       | `main` (merge commit) |

`main` and `develop` are protected: changes only through pull requests with green CI, no force-push, no deletion.

```mermaid
gitGraph
    commit id: "v1.0.0" tag: "v1.0.0"
    branch develop
    checkout develop
    branch feature/login
    commit id: "feat: login"
    checkout develop
    merge feature/login id: "squash"
    branch release/1.1.0
    commit id: "chore: bump 1.1.0"
    commit id: "fix: typo"
    checkout main
    merge release/1.1.0 id: "v1.1.0" tag: "v1.1.0"
    checkout develop
    merge main id: "back-merge"
```

## Everyday work

```shell
git switch develop && git pull
git switch -c feature/short-description

# ... changes ...
make check                       # same checks as CI, locally
git commit -m "feat: add readiness probe to web"
git push -u origin feature/short-description

gh pr create --base develop --fill
```

- Keep PRs small: one PR - one logical change
- PR title follows [Conventional Commits](#commit-messages) - it becomes the commit message after squash
- Merge after **CI OK** is green. Delete the branch after merge (GitHub does it automatically)

## Commit messages

[Conventional Commits](https://www.conventionalcommits.org/): `<type>(<optional scope>): <description>`

| Type       | When                                         | Release notes section |
| ---------- | -------------------------------------------- | --------------------- |
| `feat`     | New functionality                            | 🚀 Features           |
| `fix`      | Bug fix                                      | 🐛 Bug Fixes          |
| `perf`     | Performance improvement                      | 🐛 Bug Fixes          |
| `docs`     | Documentation only                           | 📝 Documentation      |
| `refactor` | Code change without behavior change          | 🧰 Maintenance        |
| `test`     | Tests                                        | 🧰 Maintenance        |
| `build`    | Dockerfiles, dependencies                    | 🧰 Maintenance        |
| `ci`       | GitHub Actions, Makefile, scripts            | 🧰 Maintenance        |
| `chore`    | Everything else                              | 🧰 Maintenance        |

Breaking change: `!` after type - `feat(api)!: remove /api/v1 endpoints`.

Examples: `feat(web): show build version in footer`, `fix(terraform): open RDS port only for EKS nodes`, `ci: cache npm dependencies`.

## Versioning

[Semantic Versioning](https://semver.org/) - `MAJOR.MINOR.PATCH`:

- **MAJOR** - breaking change (incompatible API, infrastructure must be recreated)
- **MINOR** - new functionality, backward compatible
- **PATCH** - bug fixes only (hotfixes are always PATCH)

The version lives in [`VERSION`](VERSION). `scripts/bump-version.sh` (or `make bump VERSION=x.y.z`) updates it everywhere: `VERSION`, `package.json`, Helm `Chart.yaml` & image tag in `values.yaml`.

## Release

```shell
# 1. Cut release branch from develop & bump version
git switch develop && git pull
git switch -c release/1.1.0
make bump VERSION=1.1.0
git commit -am "chore(release): 1.1.0"
git push -u origin release/1.1.0

# 2. Open PR into main
gh pr create --base main --title "chore(release): 1.1.0" --body "Release 1.1.0"
```

3. CI builds release candidate images `1.1.0-rc.<sha>` for **every** push to the release branch. Only fixes go here (`fix/*` PRs into `release/1.1.0`)
4. When ready - merge PR into `main` with **Create a merge commit**
5. [Release workflow](.github/workflows/release.yaml) automatically:
   - promotes images `1.1.0-rc.<sha>` -> `1.1.0` (the tested image, not a rebuild)
   - creates tag `v1.1.0` & [GitHub Release](../../releases) with notes grouped by PR labels
   - opens back-merge PR `main` -> `develop`
6. ArgoCD sees new image tag in `main` and deploys to production
7. Merge back-merge PR with **Create a merge commit**

## Hotfix

Production is broken and can't wait for the next release:

```shell
git switch main && git pull
git switch -c hotfix/1.1.1
make bump VERSION=1.1.1
git commit -am "chore(release): 1.1.1"
# ... fix ...
git commit -am "fix(api): handle empty database response"
git push -u origin hotfix/1.1.1
gh pr create --base main --title "fix: 1.1.1 hotfix"
```

Then the same as release: merge commit into `main` -> automatic release `v1.1.1` -> back-merge PR into `develop`.

## Container images

| Branch                  | Image tag            | Published to ECR |
| ----------------------- | -------------------- | ---------------- |
| pull request            | -                    | no (build & scan only) |
| `develop`               | `dev-<sha>`          | yes              |
| `release/*`, `hotfix/*` | `<version>-rc.<sha>` | yes              |
| `main` (release)        | `<version>`          | promoted from rc |

Registries: `ghcr.io/thejondaw/devops-lab/<app>` (always) and AWS ECR `devops-lab/<app>` (when AWS is configured). Tags are immutable - an image with a given tag never changes.

Every published image has signed build provenance & SBOM attestations:

```shell
gh attestation verify oci://ghcr.io/thejondaw/devops-lab/api:<tag> --repo thejondaw/devops-lab
```

## Tests

| Level | Where | What | Runs |
| --- | --- | --- | --- |
| Unit | `apps/*/tests/unit/` | Routes with mocked dependencies (database, API) | every CI run, `npm test` |
| Integration | `apps/api/tests/integration/` | API with a real PostgreSQL | CI (service container), `make app-test-integration` |
| End-to-end | `docker-compose.yaml` | Real images: web -> api -> PostgreSQL | CI job **E2E**, `make e2e` |
| Smoke | `.github/workflows/_app.yaml` | Built image starts, answers, stops on SIGTERM | CI |

Known bugs are documented with `test.failing(...)` - see [ADR-0002](docs/adr/0002-applications-kept-as-delivered.md). Fixed a bug? Jest will say the "failing" test passes - change it to `test(...)`.

Local environment: `make up` -> http://localhost:4000, `make down` to stop.

## Security checks

Platform code (Terraform, Helm, Dockerfiles, workflows) - every finding blocks CI. Fix it, or accept it with a reason in `.checkov.yaml`, `.trivyignore.yaml`, `.kube-linter.yaml`, `.hadolint.yaml` or `.gitleaksignore` in your PR. Application code - findings are reported (job summary, Security -> Code scanning). See [ADR-0006](docs/adr/0006-security-scanning.md).

Locally: `make security` (blocking checks), `make sast` (application report).

## Local checks

```shell
make help        # all targets
make check       # everything CI runs
```

Required tools: Node.js 22, Docker (or Podman) with compose, Terraform, TFLint, Helm, kubeconform, kube-linter, gitleaks, Checkov, Trivy, hadolint, actionlint, zizmor, Semgrep, make.
