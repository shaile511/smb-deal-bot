# Monitoring and alerts

Four alerts, defined in [`../helm/smb-deal-bot/files/alerts.yaml`](../helm/smb-deal-bot/files/alerts.yaml):

| Alert | Fires when | Severity |
|---|---|---|
| `DealBotJobFailed` | a follow-up, renewal, digest or backup run gave up after its retries | warning |
| `DealBotDailyJobStale` | follow-ups or the daily renewal check haven't succeeded in 26 hours | warning |
| `DealBotBackupStale` | no successful Postgres backup in 26 hours | critical |
| `DealBotPodRestarting` | an app or Postgres restarted more than 3 times in 15 minutes | warning |

They're tested three ways: `promtool test rules` (unit tests with made-up metrics, in every CI run), and the
`alerts-e2e` workflow, which installs the real stack, breaks the backup on purpose and waits for the alert.

## Turn it on (laptop kind cluster)

Needs about 1.5 to 2 GB of free RAM for Docker.

```powershell
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
kubectl create namespace monitoring
kubectl -n monitoring create secret generic alertmanager-slack --from-literal=url=<Slack incoming webhook URL>
helm install monitoring prometheus-community/kube-prometheus-stack --version 94.2.2 -n monitoring -f deploy/monitoring/values.yaml
```

Then add `--set monitoring.enabled=true` to your usual `helm upgrade` for smb-deal-bot.

See it work: stop Postgres and run a backup, which fails, and a Slack message arrives a few minutes later:

```powershell
kubectl -n smb-deal-bot scale statefulset/postgres --replicas=0
kubectl -n smb-deal-bot create job --from=cronjob/postgres-backup postgres-backup-test
# when done:
kubectl -n smb-deal-bot scale statefulset/postgres --replicas=1
kubectl -n smb-deal-bot delete job postgres-backup-test
```

Look at alerts directly: `kubectl -n monitoring port-forward svc/monitoring-kube-prometheus-prometheus 9090`, then open
http://localhost:9090/alerts.
