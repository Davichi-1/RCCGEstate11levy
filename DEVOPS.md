# DevOps kit for the levy portal

## Run it locally with Docker
    docker compose up --build        # then open http://localhost:8080

## Run it on Kubernetes (local, kind)
    ./scripts/demo.sh up
    ./scripts/demo.sh release
    ./scripts/demo.sh open           # in a second terminal

## Demo moves
    ./scripts/demo.sh release        # edit something first: zero-downtime rolling update
    ./scripts/demo.sh kill           # self-healing
    ./scripts/demo.sh load           # autoscaling (stop with ./scripts/demo.sh stop-load)
    ./scripts/demo.sh rollback       # undo a bad release

## Pipeline (.github/workflows/ci.yml)
secrets scan -> build -> Trivy scan -> throwaway Kubernetes cluster + smoke test -> publish image to GHCR.
After the first push to main, make the package public: GitHub > your profile > Packages > rccgestate11levy > Package settings > Change visibility.

## Security headers
Report-only first. Check the browser console (F12) for "Content-Security-Policy-Report-Only" messages.
When it is clean, build with CSP_MODE=enforce:
    docker build --build-arg CSP_MODE=enforce -t levy:enforce .
(In CI, change the build step's `build-args` to `CSP_MODE=enforce`.)

## Optional: deploy to a real cluster from CI
Add repo secret KUBE_CONFIG_B64 (your kubeconfig, base64), add repo variable DEPLOY_ENABLED=true.
