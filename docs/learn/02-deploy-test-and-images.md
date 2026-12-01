# Phase 2: prove it deploys, and ship real images

The formal record is [ADR 0002](../adr/0002-deploy-test-and-immutable-images.md).

## Words you'll need

- **Container image:** a packaged copy of an app plus everything it needs to run. `docker build` makes one.
- **Registry:** a place to store images so a cluster can download them. Here it's GitHub Container Registry
  (`ghcr.io`), which is free for public repos.
- **Tag:** the label after the colon in `quote-desk:abc123`. A tag can be moved to a different image unless you
  choose never to.
- **Commit SHA:** the unique ID of a git commit. Using it as the tag means "this image is exactly that commit".
- **Immutable:** never changes. An immutable tag always points at the same image.
- **kind:** "Kubernetes in Docker". A full Kubernetes cluster running inside Docker containers. It's the same tool
  as your `kubernetes-lab` cluster, and CI makes a fresh one for every PR.
- **Smoke test:** a quick "does it turn on without smoke?" check, as opposed to detailed tests.
- **Trivy:** a scanner that lists known security holes (CVEs) in the software inside an image.

## What changed

1. **Every PR is deployed to a brand-new Kubernetes cluster in CI.** CI builds the 3 images, scans them, installs
   the whole Helm chart, checks each app's health page, and runs each scheduled job once. Then the cluster is thrown away.
2. **Every merge to `main` publishes the images** to `ghcr.io/shaile511/smb-deal-bot/<service>:<commit SHA>`.
3. **The chart now asks which commit to run** (`--set imageTag=<SHA>`), and refuses to guess.
4. **No more `rollout restart`.** Kubernetes only restarts pods when the pod's description changes. With `:dev`
   it never changed, so you had to force it. A new SHA is a change, so Kubernetes rolls the pods by itself.

## Why it matters

Before: "it works on my laptop". After: every change is proven to install and start on real Kubernetes before
it can merge. Every running pod can be traced to the exact commit it came from. Rolling back is just
deploying an older SHA.

## How to explain it in an interview

> "Every PR spins up a kind cluster in GitHub Actions, installs the full Helm chart, waits for readiness, hits each
> service's health endpoint and triggers each CronJob, so a broken manifest can't merge. Images are only published
> from main, tagged with the commit SHA. Tags are immutable, so deploys and rollbacks are the same operation,
> and I always know exactly what code is running. Images are scanned with Trivy. PRs fail on fixable criticals,
> and everything else goes to the Security tab."

Likely follow-up questions:

- **Why not `:latest`?** Two machines can pull different images under the same name, and Kubernetes won't
  notice a change. You lose traceability and easy rollback.
- **Why not block on HIGH vulnerabilities?** The base image often has HIGH findings with no fix available. Blocking on
  those would stop unrelated work without making anything safer. Fixable criticals are the actionable ones.
- **What does the deploy test not catch?** Anything cloud-specific: load balancers, real storage classes, IAM. It
  proves the chart and the apps, not the infrastructure.

## Try it yourself

After this merges, wait for the "release" workflow to finish on GitHub (Actions tab), then on your laptop:

```powershell
git pull
helm upgrade --install smb-deal-bot deploy/helm/smb-deal-bot -n smb-deal-bot `
  --set imageTag=$(git rev-parse HEAD) `
  --set leadRadar.enabled=true --set quoteDesk.enabled=true --set accountWatch.enabled=true `
  --set quoteDesk.linearTeamKey=THE --set accountWatch.linearTeamKey=THE
kubectl -n smb-deal-bot get pods -o jsonpath="{..image}"
```

The last line prints the image of every pod, and you'll see your commit SHA in each one.
