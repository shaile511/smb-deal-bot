# Phase 3a: lock the pods down, wall off the database, back it up

The formal record is [ADR 0003](../adr/0003-pod-security-network-policy-backups.md).

## Words you'll need

- **Root:** the all-powerful admin user on Linux. A hacked app running as root can do anything inside its container,
  and sometimes escape it.
- **securityContext:** the part of a Kubernetes pod definition that says what the container is allowed to do: which
  user it runs as, and whether it may gain more power or write to its own files.
- **Linux capabilities:** root's powers split into small pieces (change network settings, bypass file permissions, and so on).
  "Drop ALL" means the app gets none of them.
- **Read-only root filesystem:** the app can't change its own files. Malware can't plant anything. Only `/tmp` is writable,
  and it disappears when the pod restarts.
- **Pod Security Standard "restricted":** Kubernetes' official strictest profile. Label a namespace with it, and
  Kubernetes refuses to start any pod that breaks the rules.
- **NetworkPolicy:** a firewall rule between pods. "Default deny" means nothing may connect to anything unless a rule allows it.
- **pg_dump:** the standard Postgres tool that writes the whole database out as a file you can load back.

## What changed

1. **Every pod is locked down**: non-root, no extra powers, read-only files, no Kubernetes API token.
2. **Network walls**: only Quote Desk, Account Watch, their scheduled jobs and the backup job can reach Postgres.
   Lead Radar doesn't use the database, so it can't reach it either. That's "least privilege".
3. **A backup every night** at 1 AM Eastern, kept for 7 days, plus a one-command restore.
4. **CI proves all of it on every PR**: the strict profile is enforced, a stranger pod is refused by Postgres, and a
   backup is taken and then restored.

## Why it matters

Before: if any one app was hacked, the attacker had a root shell and could reach the database. After: they get a
powerless user, can't change files, and can't even see the database from Lead Radar. That's "defense in depth":
several layers, so one failure isn't a disaster. The backup covers the other kind of failure, which is mistakes.

## How to explain it in an interview

> "Every workload meets the restricted Pod Security Standard: non-root, no capabilities, read-only root filesystem,
> no service account token. CI enforces the standard on the test namespace, so a regression can't merge. Ingress is
> default-deny with NetworkPolicy, and only pods carrying a db-access label can reach Postgres. CI checks the negative
> case too. Postgres has a nightly pg_dump with 7-day retention, and CI restores a backup on every PR, because a backup
> you've never restored is just a hope."

Likely follow-up questions:

- **Why no egress rules?** The apps call outside APIs whose IP addresses change. Plain NetworkPolicy only understands IPs,
  so you'd need a CNI with DNS-aware policy, like Cilium. That's a real next step on a cloud cluster.
- **Is the backup enough for disaster recovery?** No, and say so. It lives on the same cluster. Real DR copies it
  off-cluster (S3/GCS) and has a recovery-time target. This covers human error.
- **Why UID 10001?** It's high enough to not collide with real users on the host, and numeric, so Kubernetes can check
  `runAsNonRoot` without reading the image's user list.

## Try it yourself

After this merges and you redeploy:

```powershell
kubectl -n smb-deal-bot exec deploy/quote-desk -- id                   # uid=10001, not root
kubectl -n smb-deal-bot exec deploy/quote-desk -- touch /app/hack.txt  # fails: read-only file system
kubectl -n smb-deal-bot create job --from=cronjob/postgres-backup backup-now
kubectl -n smb-deal-bot logs job/backup-now                            # "backup ok: ..."
```
