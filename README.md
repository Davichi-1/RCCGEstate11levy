# LevyOps: A Secure, Self-Healing DevOps Platform for the RCCG Estate 11 Levy Portal

Docker, Kubernetes, CI/CD, DevSecOps and monitoring for a real community web app.

## What this project is
The **RCCG Estate 11 Levy Portal** is a web app where estate residents pay their yearly levy by bank transfer and admins approve the payments. It is a static front end (`index.html` + `config.js`) backed by Supabase, and the live site is hosted on Vercel.

This project builds the **platform around the app** the way a real team would run it: packaged in a container, deployed on Kubernetes, tested and scanned automatically on every change, and monitored in real time.

## What was built
| Area | What it does |
|---|---|
| **Docker** | Two-stage build. Stage 1 generates security headers from the real `index.html` (Content-Security-Policy hashes are computed at build time). Stage 2 is a small non-root `nginx/nginx-unprivileged` image with a health endpoint. |
| **Kubernetes** | Namespace with the `restricted` Pod Security level, Deployment (2 replicas, rolling updates with zero unavailable pods, readiness and liveness probes, CPU and memory limits, read-only filesystem, non-root, all capabilities dropped), Service, Ingress and a Horizontal Pod Autoscaler (2 to 6 pods at 50% CPU). |
| **CI/CD** | GitHub Actions: Gitleaks secret scan, image build, Trivy vulnerability scan (pinned to a safe version), deploy to a throwaway `kind` cluster, smoke test of the health endpoint and security headers, and publish to GitHub Container Registry on `main`. An optional deploy job with automatic rollback is included but switched off. |
| **Dependency updates** | Dependabot opens pull requests for outdated Actions and base images, and the pipeline tests each one. |
| **Monitoring** | Prometheus and Grafana (kube-prometheus-stack, trimmed for a small server) with CPU and memory dashboards per namespace and pod. |
| **Security headers** | nginx sends HSTS, X-Frame-Options, nosniff, Referrer-Policy, Permissions-Policy, COOP and a Content-Security-Policy (report-only first), and hides its version. |

## Architecture
```
 git push / pull request
          |
          v
   GitHub Actions  --->  Gitleaks (secrets) -> build -> Trivy (CVEs)
          |                                        |
          |                    throwaway kind cluster: deploy + smoke test
          v
   GHCR image (on main)

 Kubernetes (kind on AWS EC2, Ubuntu)
   Namespace "levy":   Deployment (2-6 pods, nginx) <- Service <- Ingress / port-forward
                       HPA scales on CPU
   Namespace "monitoring": Prometheus + Grafana
```

## Repository layout
```
Dockerfile, nginx.conf, docker-compose.yml   container build and local run
tools/gen-security-headers.py                generates the CSP and headers at build time
k8s/                                         namespace, deployment, service, ingress, hpa
.github/workflows/ci.yml                     the pipeline
.github/dependabot.yml                       automatic dependency update PRs
scripts/demo.sh                              local Kubernetes demo (kind): release, kill, load, rollback
monitoring/values.yaml                       Prometheus and Grafana settings
evidence/                                    screenshots and command outputs
```

## How to run it
**Locally with Docker**
```
docker compose up --build        # open http://localhost:8080
```
**On Kubernetes (needs docker, kind, kubectl)**
```
./scripts/demo.sh up             # cluster + metrics-server + service + autoscaler
./scripts/demo.sh release        # build, load and roll out a new version
./scripts/demo.sh open           # http://localhost:8080
./scripts/demo.sh kill           # delete a pod, watch it self-heal
./scripts/demo.sh load           # generate traffic, watch autoscaling
./scripts/demo.sh stop-load
./scripts/demo.sh rollback       # undo the latest release
./scripts/demo.sh down
```
**Monitoring (needs helm)**
```
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm upgrade --install monitoring prometheus-community/kube-prometheus-stack \
  --namespace monitoring --create-namespace -f monitoring/values.yaml \
  --set grafana.adminPassword="$(openssl rand -base64 12 | tr -d '/+=')" --wait
```

## What was tested
- **Rolling update:** new releases rolled out one pod at a time with no downtime.
- **Self-healing:** a deleted pod was replaced and Running in about 7 seconds while the other pod kept serving.
- **Autoscaling:** under generated load, CPU reached 140% of the target and Kubernetes scaled from 2 to 6 pods; it scaled back down after the load stopped.
- **Rollback:** `rollout undo` returned to the previous image, then a new release moved forward again.
- **Pipeline:** the secret scan, build, vulnerability scan, throwaway-cluster deploy and smoke test all pass on the pull request and on `main`.
- **Real catch:** the first pipeline run failed because Trivy found critical nginx vulnerabilities (CVE-2026-113425 and others). The original base image `nginxinc/nginx-unprivileged` had been archived at nginx 1.30.6. Switching to the maintained `nginx/nginx-unprivileged` fixed it, and the cluster now runs nginx 1.30.8.
- **Monitoring:** Grafana showed CPU and memory per pod and the extra pods during the load test.
- **Security headers:** verified with `curl -sI`, and the nginx version is not disclosed.

See [`evidence/EVIDENCE.md`](evidence/EVIDENCE.md) for the screenshots.

## Security notes
- No passwords, private keys or tokens are in this repository. The Supabase key in `config.js` is a **publishable** key that ships to every browser by design, so it is allow-listed in `.gitleaks.toml`.
- The Grafana admin password is generated randomly at install time and is not stored in Git.
- The cluster API and Grafana are reached through private SSH tunnels; nothing is exposed to the internet.

## Limitations (honest list)
- The live site still runs on **Vercel**. This repository is the platform built to run it; deploying to the cluster from the pipeline is the next step (a gated deploy job is included but disabled).
- The cluster is a single-node `kind` cluster on one EC2 server, so it is a demonstration environment and not highly available.
- The Content-Security-Policy runs in **report-only** mode so it cannot break the live site; it can be switched to enforcing with `--build-arg CSP_MODE=enforce`.
- The Docker base image tag follows nginx stable; pinning to a digest would be stricter.
- Application-level and database hardening of the portal, and payments in other currencies, are planned next steps and are not part of this repository.
