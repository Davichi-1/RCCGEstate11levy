# Evidence

Screenshots and command outputs showing each part of the project working.

| File | What it shows |
|---|---|
| `01-pipeline-green.png` | GitHub Actions run: secrets scan, image build, Trivy scan, throwaway-cluster deploy and smoke test all passed |
| `02-trivy-catch.png` | The first pipeline run failing: Trivy found critical nginx vulnerabilities in the archived base image |
| `03-pods-running.png` | `./scripts/demo.sh status`: 2 pods Running, autoscaler active |
| `04-self-healing.png` | `./scripts/demo.sh kill`: a deleted pod is replaced in about 7 seconds |
| `05-autoscaling-table.png` | Autoscaler during load: CPU 140% against a 50% target, replicas 2 to 6 |
| `06-grafana-autoscaling.png` | Grafana namespace dashboard during the load test, showing the extra pods |
| `07-rollback.png` | `./scripts/demo.sh rollback`: image goes back to the previous release |
| `08-nginx-patched.png` | `kubectl -n levy exec deploy/levy -- nginx -v` showing nginx 1.30.8 |
| `09-security-headers.png` | `curl -sI http://localhost:8080` showing the security headers and no nginx version |
