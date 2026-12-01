# Phase 3b: get told when the scheduled work breaks

The formal record is [ADR 0004](../adr/0004-alerting-on-jobs.md). Setup steps: [deploy/monitoring](../../deploy/monitoring/README.md).

## Words you'll need

- **Observability:** being able to tell from the outside what a system is doing and whether it's healthy.
- **Prometheus:** a database of numbers over time ("metrics"). It checks your cluster every few seconds and stores
  readings like "this job failed: 1".
- **kube-state-metrics:** turns Kubernetes' own state into Prometheus numbers: which jobs failed, when each
  CronJob last succeeded, how often a container restarted.
- **Alert rule:** a question Prometheus asks over and over, like "has the backup succeeded in the last 26 hours?". If the
  answer is bad for long enough, the alert "fires".
- **Alertmanager:** receives fired alerts and sends them somewhere useful (Slack here), grouping duplicates.
- **promtool:** Prometheus' command-line tool. `promtool test rules` runs unit tests on alert rules with made-up data.

## What changed

1. Four alerts: a scheduled job failed, the daily jobs haven't succeeded in 26 hours, the backup hasn't succeeded in 26
   hours (critical), and an app keeps crashing. They post to Slack.
2. The alerts are **unit-tested** on every CI run, for example: "a backup that last worked 27 hours ago must alert, one from an
   hour ago must not".
3. A separate test **really breaks the backup** in a throwaway cluster and waits for Prometheus to raise the alarm.
4. It's **switched off by default**, because the monitoring stack needs about 2 GB of RAM.

## Why it matters

The scheduled jobs are the part of this project that works while nobody is looking, so when one fails, nobody notices.
A missed renewal reminder costs a customer, and a missed backup costs data. Monitoring the things that fail silently
is the core of an on-call mindset.

## What the test caught on day one

The first time the end-to-end test stopped Postgres and ran a backup, the backup **succeeded**. The command was
`pg_dump | gzip > file`, and a shell judges a pipe by its *last* command. `pg_dump` failed to connect, but `gzip`
happily compressed nothing and exited 0, leaving a valid, empty backup file. A real outage would have produced a week
of empty "successful" backups, and no alert would ever fire. The fix is `set -o pipefail` (the pipe fails if any part
fails), plus a check that the dump ends with pg_dump's "dump complete" line.

That's the best story in this repo for an interview: *the test that broke things on purpose found a bug that
quietly defeated both the backup and its alert.*

## How to explain it in an interview

> "I alert on outcomes, not on noise. The workloads that matter here are CronJobs, so the alerts use kube-state-metrics:
> job failures, time since the last successful run, and crash loops. The backup going stale is critical, everything else
> is a warning. The rules ship as a plain file that promtool unit-tests in CI, and a separate workflow breaks the backup
> in a kind cluster and asserts that Prometheus fires. I deliberately didn't put metrics on the Streamlit UIs, because
> they're single-user dashboards and request metrics there would be theater."

Likely follow-up questions:

- **Why 26 hours, not 24?** The job runs daily. 24 hours would race the schedule and alert on a run that's merely a bit late.
  The extra 2 hours absorb jitter and retries.
- **What can't this catch?** The whole cluster dying, since then Prometheus dies too. The fix is an external "dead man's
  switch" that expects a regular ping and alerts when it stops.
- **How do you avoid alert fatigue?** Few alerts, each one actionable, with the command to investigate in the message.
  The stack's always-on Watchdog alert is routed to nowhere.

## Try it yourself

Follow "Turn it on" in [deploy/monitoring/README.md](../../deploy/monitoring/README.md), then run the "See it work"
commands and watch Slack.
