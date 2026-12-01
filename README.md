# smb-deal-bot

[![ci](https://github.com/shaile511/smb-deal-bot/actions/workflows/ci.yaml/badge.svg)](https://github.com/shaile511/smb-deal-bot/actions/workflows/ci.yaml)

Automation for the stages of a small-business (SMB) sales deal: prospecting, quoting, follow-up, onboarding and renewal.
Three small services, all on made-up data, run together on Kubernetes from one Helm chart. Work is planned and tracked in Linear.

**[Project site](https://shaile511.github.io/smb-deal-bot/)** · **[Try the Lead Radar demo](https://smb-deal-bot-3apc4tq4ht4vadxa98meca.streamlit.app/)** (demo mode: sample emails, Linear preview only).
**[Try the Quote Desk demo](https://smb-deal-bot-pb9vfrp4g6dybpmerysglx.streamlit.app/)** (demo mode: simple notes parser, follow-ups stay in the app).
**[Try the Account Watch demo](https://smb-deal-bot-89794sqkc7zjl774i4b9mk.streamlit.app/)** (demo mode: reminders stay in the app, digest shown on screen).

> All companies, people, prices and products in this repo are fictional. The demo provider is "Northwind Connect", a made-up telecom and IT services company.

## The three services

| Service | Deal stages | What it does | Status |
| --- | --- | --- | --- |
| [Lead Radar](services/lead-radar/) | Prospecting | Scores a territory list on fit and contract timing, explains each score, drafts a first email | Working: scoring, email drafts, Linear issues |
| [Quote Desk](services/quote-desk/) ([demo](https://smb-deal-bot-pb9vfrp4g6dybpmerysglx.streamlit.app/)) | Quoting, follow-up | Turns call notes into a priced PDF quote, then runs follow-ups that stop when the client replies | Working: quotes, PDF, Linear follow-ups, CronJob |
| [Account Watch](services/account-watch/) ([demo](https://smb-deal-bot-89794sqkc7zjl774i4b9mk.streamlit.app/)) | Onboarding, renewal | Tracks onboarding steps, scores account health with reasons, raises renewals in Linear at 90 days and escalates them at 60 and 30, posts a weekly Slack digest | Working: checklists, health, Linear renewals, daily and weekly CronJobs |

Each service also creates work in Linear through its API (top leads, follow-up tasks, overdue onboarding and renewal issues). See [docs/linear.md](docs/linear.md).

## Architecture

What runs in the cluster:

```
                 +------------------ Kubernetes namespace: smb-deal-bot ------------------+
                 |                                                                        |
  browser --(kubectl port-forward)--> lead-radar     (Deployment + Service)               |
                 |                    quote-desk     (Deployment + Service) ---+          |
                 |                    quote-desk-followups  (daily CronJob) ---+          |
                 |                    account-watch  (Deployment + Service) ---+-> Postgres
                 |                    account-watch-daily   (daily CronJob) ---+  (StatefulSet)
                 |                    account-watch-digest (weekly CronJob) ---+          |
                 |                                                                        |
                 +--------------------------------+---------------------------------------+
                                                  |
                         Claude API, Linear API and a Slack webhook (keys from a Secret)
```

Lead Radar generates its own fake leads and keeps nothing in Postgres. Quote Desk and Account Watch store their data there (in separate tables), so each app and its CronJobs see the same data. There is no Ingress.

## Repo layout

```
services/        one folder per service (Lead Radar, Quote Desk, Account Watch)
data/            fake-data rules and sources (the generator is services/lead-radar/lead_radar/generate.py)
deploy/helm/     one Helm chart for the whole stack
deploy/kind/     config for a free local Kubernetes cluster
docs/            planning notes, Linear setup, architecture decisions (docs/adr), plain-language notes (docs/learn)
```

## Run it locally on Kubernetes

Needs [Docker](https://docs.docker.com/get-docker/), [kind](https://kind.sigs.k8s.io/), [kubectl](https://kubernetes.io/docs/tasks/tools/) and [Helm](https://helm.sh/docs/intro/install/).

```bash
kind create cluster --config deploy/kind/kind-config.yaml
cp .env.example .env            # fill in your own keys; .env is never committed
kubectl create namespace smb-deal-bot
kubectl -n smb-deal-bot create secret generic smb-deal-bot-secrets --from-env-file=.env
helm install smb-deal-bot deploy/helm/smb-deal-bot -n smb-deal-bot   # Postgres only; see below to add the apps
kubectl -n smb-deal-bot get pods
```

### Deploy a version

Every merge to `main` that passes CI publishes all three images to GitHub Container Registry, tagged with
that commit's SHA (for example `ghcr.io/shaile511/smb-deal-bot/quote-desk:826037f...`). A tag is never
reused, so deploying means choosing a commit:

```powershell
git fetch origin main
helm upgrade --install smb-deal-bot deploy/helm/smb-deal-bot -n smb-deal-bot `
  --set imageTag=$(git rev-parse origin/main) `
  --set leadRadar.enabled=true --set quoteDesk.enabled=true --set accountWatch.enabled=true `
  --set quoteDesk.linearTeamKey=THE --set accountWatch.linearTeamKey=THE
```

A new SHA changes the pod spec, so Kubernetes rolls the pods by itself: no `rollout restart`. To roll back,
run the same command with an older SHA, or `helm rollback smb-deal-bot -n smb-deal-bot`.

To run images you built yourself (no registry), build and `kind load` them with any tag, then add
`-f deploy/helm/values-local-images.yaml --set imageTag=<that tag>`. CI's deploy test does exactly this.

### On Windows or Mac with Docker Desktop

No kind needed: Docker Desktop has Kubernetes built in. In Docker Desktop, open Settings > Kubernetes, tick **Enable Kubernetes** and wait for the green "Kubernetes running" light. Install Helm with `winget install Helm.Helm` (Windows) or `brew install helm` (Mac). Then, from the repo root, create the namespace and Secret as above and use the "Deploy a version" command. Reach an app with `kubectl -n smb-deal-bot port-forward svc/lead-radar 8501:80` and open http://localhost:8501. Remove everything with `helm uninstall smb-deal-bot -n smb-deal-bot`.

By default the chart starts Postgres only. Turn a service on with `--set leadRadar.enabled=true` (or `quoteDesk`, `accountWatch`). `imageTag` is required whenever a service is on.

## Security and backups

- **Locked-down pods.** Every pod runs as a non-root user with no Linux capabilities, no privilege escalation,
  a read-only filesystem (only `/tmp` is writable) and no Kubernetes API token. That meets the "restricted"
  [Pod Security Standard](https://kubernetes.io/docs/concepts/security/pod-security-standards/). To have
  Kubernetes enforce it on your cluster:
  `kubectl label namespace smb-deal-bot pod-security.kubernetes.io/enforce=restricted`
- **Network rules.** Pods accept no connections unless a rule allows it. Postgres only accepts the pods labelled
  `smb-deal-bot/db-access=true` (Quote Desk, Account Watch, their jobs, the backup). Lead Radar, which has no
  database, can't reach it. The web apps accept HTTP on their port. This needs a network plugin that enforces
  NetworkPolicy: kind's default one does from kind v0.24; Docker Desktop's does not, so there the rules are ignored.
- **Nightly backup.** The `postgres-backup` CronJob runs `pg_dump` at 06:00 UTC into the `postgres-backups`
  volume and keeps 7 days. To restore the newest backup (this overwrites current data):

  ```powershell
  kubectl -n smb-deal-bot delete job postgres-restore --ignore-not-found
  kubectl -n smb-deal-bot apply -f deploy/postgres-restore-job.yaml
  kubectl -n smb-deal-bot logs -f job/postgres-restore
  ```

  CI takes a backup and restores it on every PR, so the restore path is tested, not just written down.
  These backups live on the same cluster: they protect against mistakes and bad data, not against losing the
  cluster. See [ADR 0003](docs/adr/0003-pod-security-network-policy-backups.md).

- **Alerts.** Optional Prometheus alerts post to Slack when a scheduled job fails, the backup goes stale or an app
  crash-loops. They're unit-tested in CI. Setup: [deploy/monitoring](deploy/monitoring/README.md).

## Quality checks

Every pull request runs, in GitHub Actions:

- `ruff check` and `ruff format --check` (one config, `ruff.toml`)
- each service's tests with an 85% coverage floor, then a container image build
- `helm lint --strict`, a full render, and kubeconform against the Kubernetes schemas
- a deploy test: build the images, scan them with Trivy, install the whole chart into a throwaway kind
  cluster with the "restricted" Pod Security Standard enforced, check every app's health endpoint, run every
  CronJob once, take a database backup and restore it, and check that Postgres refuses pods it shouldn't trust
- `promtool` checks and unit tests for the alert rules. When `deploy/` changes, the `alerts-e2e` workflow installs the
  real monitoring stack, breaks the backup on purpose and waits for the alert

Run the same checks locally from a service folder:

```
pip install -r requirements-dev.txt ruff==0.17.6
ruff check .. && ruff format --check ..
python -m pytest -q tests --cov=<package> --cov-fail-under=85
```

Why each choice was made: [docs/adr](docs/adr).

## Project tracking

Planned in Linear (workspace "The Deal Bot"). Pull requests reference Linear issue IDs so they link automatically.
