# 4. Alert on what fails silently: the scheduled jobs and the backup

- Status: accepted
- Date: 2026-12-01

## Context

The CronJobs do the work a sales rep relies on without looking: follow-up reminders, renewal issues, the weekly
digest, the nightly backup. When one fails, nothing tells anyone. The web apps are single-user dashboards. If one is
down, the person using it notices at once.

## Decision

1. **kube-prometheus-stack**, trimmed to Prometheus, Alertmanager and kube-state-metrics. The alerts are built on
   kube-state-metrics (job failures, last successful CronJob run, container restarts), so the apps need no code changes.
2. **Four alerts**: job failed, daily jobs stale for 26 hours, backup stale for 26 hours (critical), crash loop.
   Alertmanager posts to Slack. The webhook URL is mounted from a Secret, never written in values.
3. **Rules live in a plain file** in the chart (`files/alerts.yaml`), wrapped in a PrometheusRule by a template, so
   `promtool` can check and unit-test the exact file that ships.
4. **Three levels of testing**: `promtool check`, `promtool test rules` with fake series (every CI run), and an
   `alerts-e2e` workflow that installs the real stack, stops Postgres, runs a backup, and waits for the alert to fire.
5. **Off by default** (`monitoring.enabled=false`): the stack costs about 1.5 to 2 GB of RAM on a laptop.

## Alternatives rejected

- **App metrics (`/metrics` on the Streamlit apps)**: request rates on single-user dashboards say little. Not worth
  instrumenting until there's an API with real traffic.
- **Structured JSON logs + Loki**: useful once there's a log store to query. Without one, it's formatting for nobody.
  The jobs already exit non-zero on failure, which is the signal the alerts use.
- **A "dead man's switch" (healthchecks.io)**: catches a dead cluster, which in-cluster alerting can't. That's the next
  step on a real deployment, at the cost of an external service.
- **Grafana dashboards**: nice for demos, but nobody watches a dashboard for a nightly job. Alerts come to you.

## Consequences

- Silent failures in the scheduled work now reach Slack within minutes.
- In-cluster alerting can't report the cluster's own death. The Watchdog route exists for when an external
  dead man's switch is added.
- `DealBotJobFailed` keeps firing until the failed Job is deleted or ages out of the CronJob's history (3 kept).
  That's deliberate: someone should look at it.
