# 3. Restricted pods, default-deny network rules, nightly backups that CI restores

- Status: accepted
- Date: 2026-12-01

## Context

The apps already ran as a non-root user, but nothing stopped them from regaining root through privilege
escalation. They could write anywhere in their image and talk to any pod. Any pod in the cluster could connect
to Postgres. The database had no backup.

## Decision

1. **Every pod meets the "restricted" Pod Security Standard**: `runAsNonRoot` with a numeric UID (10001 for the
   apps, 70 for Postgres, matching their images), `allowPrivilegeEscalation: false`, all capabilities dropped,
   `seccompProfile: RuntimeDefault`, `readOnlyRootFilesystem` with an `emptyDir` for `/tmp` (and
   `/var/run/postgresql`), and no service account token, since nothing calls the Kubernetes API.
   CI enforces the standard on its test namespace, so a regression fails the PR.
2. **NetworkPolicy, default deny on ingress.** Postgres admits only pods labelled `smb-deal-bot/db-access=true`.
   The web apps admit their HTTP port. CI checks the negative case: an unlabelled pod is refused by Postgres,
   with a control probe so "refused" can't be confused with "probe broken".
3. **Nightly `pg_dump` CronJob** to a separate volume, keeping 7 days, written to a temporary name and checked
   before it counts. A restore Job manifest restores the newest backup. CI backs up and restores on every PR.

## Alternatives rejected

- **Egress rules too.** The apps call Anthropic, Linear and Slack. Their IPs change, so plain NetworkPolicy
  can't name them without a CNI that supports DNS-based rules (Cilium, Calico Enterprise). Ingress-only gives most
  of the value. Egress is the next step on a real cluster.
- **Volume snapshots or a backup operator (Velero, CloudNativePG).** Better on a cloud cluster with a snapshot-capable
  storage class and object storage. Overkill for one small database on kind, and not available there.
- **Running Postgres through an operator** instead of the plain StatefulSet. It's the production answer (failover,
  point-in-time recovery). Kept for when there's a cloud cluster.

## Consequences and honest limits

- Backups sit on the same cluster as the database. They cover mistakes and bad data, not a lost cluster or laptop.
  Off-cluster copies (object storage) are needed for real disaster recovery.
- NetworkPolicy is only as good as the network plugin. kind's enforces it (v0.24+); Docker Desktop's ignores it silently.
- A read-only filesystem means any future code that writes to disk must use `/tmp` or a mounted volume. It will
  fail loudly in CI if it doesn't.
