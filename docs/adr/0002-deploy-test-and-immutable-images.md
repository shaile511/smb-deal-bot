# 2. Deploy every PR to a throwaway cluster; publish images tagged by commit SHA

- Status: accepted
- Date: 2026-12-01

## Context

CI linted and schema-checked the Helm chart, but never installed it, so "the chart deploys and the apps
start" was unproven until someone tried it by hand. Images were built in CI and thrown away. Locally every
image was tagged `:dev`, so a redeploy needed `kubectl rollout restart` (Kubernetes saw no change in the pod
spec), and nothing recorded which code a running pod contained.

## Decision

1. **Deploy test on every PR.** A `deploy-test` job creates a kind cluster inside the GitHub runner, builds
   the three images, installs the whole chart with every service on, then checks: all pods become ready
   (`helm --wait`), each app's `/_stcore/health` answers through its Service, and each CronJob completes
   when triggered by hand. On failure it dumps pods, logs and events.
2. **Images published only from `main`, tagged with the full commit SHA**, to GitHub Container Registry, by a
   separate `release` workflow that runs only after CI passes on a push to `main`. A moving `main` tag is
   also pushed for convenience, but the chart deploys by SHA.
3. **The chart requires `imageTag`.** It fails to render without one, rather than guessing.
4. **Trivy scans every image.** In PRs it fails on CRITICAL vulnerabilities that have a fix. On `main` it
   uploads CRITICAL and HIGH findings to GitHub's Security tab.
5. Third-party container images used in CI (Trivy, curl) are pinned by digest, like the actions.

## Alternatives rejected

- **`:latest` or `:main` as the deploy tag**: mutable. Two clusters can run different code under the same
  tag, and a redeploy needs a forced restart. Rollback means rebuilding.
- **Semantic version tags (v1.2.3)**: worth it for software others install. For a service deployed by its
  own team, the SHA is the version and needs no release ceremony.
- **minikube or k3d in CI**: both work. kind is what the local cluster already uses, so CI and laptop match.
- **A real cloud cluster for the deploy test**: costs money and needs credentials in CI, for the same signal.
- **Failing PRs on HIGH vulnerabilities**: the Python base image regularly carries HIGH findings with no fix
  yet, which would block unrelated PRs. CRITICAL-with-fix is actionable; the rest is reported.

## Consequences

- Each PR takes a few minutes longer (the deploy test).
- "Which code is running?" is answered by `kubectl get pods -o jsonpath='{..image}'`.
- Deploy and rollback are the same command with a different SHA. `helm rollback` also works.
- The first push creates the three GHCR packages. If GitHub makes them private, they must be set to public
  once (Package settings > Change visibility) so a cluster can pull without credentials.
