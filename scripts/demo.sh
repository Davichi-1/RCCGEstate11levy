#!/usr/bin/env bash
# Local demo on kind (Kubernetes in Docker). Run from the repo root in WSL or Git Bash.
# Needs: docker, kind, kubectl.
#   ./scripts/demo.sh up        create cluster + metrics + service + autoscaler
#   ./scripts/demo.sh release   build a new image and roll it out (zero downtime)
#   ./scripts/demo.sh open      open the app on http://localhost:8080 (Ctrl+C to stop)
#   ./scripts/demo.sh status    show deployment, pods and autoscaler
#   ./scripts/demo.sh kill      delete one pod, watch Kubernetes replace it
#   ./scripts/demo.sh load      start load generators, watch the autoscaler
#   ./scripts/demo.sh stop-load stop the load generators
#   ./scripts/demo.sh rollback  go back to the previous version
#   ./scripts/demo.sh down      delete the cluster
set -euo pipefail
CLUSTER=levy
NS=levy

case "${1:-help}" in
  up)
    kind create cluster --name "$CLUSTER"
    kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
    kubectl -n kube-system patch deployment metrics-server --type=json \
      -p '[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]'
    kubectl apply -f k8s/namespace.yaml -f k8s/service.yaml -f k8s/hpa.yaml
    echo "Cluster ready. Now run: ./scripts/demo.sh release"
    ;;
  release)
    TAG="v$(date +%H%M%S)"
    docker build -t "levy:$TAG" .
    kind load docker-image "levy:$TAG" --name "$CLUSTER"
    sed "s#image: .*#image: levy:$TAG#" k8s/deployment.yaml | kubectl apply -f -
    kubectl -n "$NS" rollout status deployment/levy --timeout=180s
    echo "Released levy:$TAG"
    ;;
  open)
    echo "Open http://localhost:8080  (Ctrl+C to stop)"
    kubectl -n "$NS" port-forward svc/levy 8080:80
    ;;
  status)
    kubectl -n "$NS" get deploy,pods,hpa
    ;;
  kill)
    POD=$(kubectl -n "$NS" get pods -o name | head -1)
    echo "Deleting $POD"
    kubectl -n "$NS" delete "$POD" --wait=false
    kubectl -n "$NS" get pods -w
    ;;
  load)
    for i in 1 2 3; do
      kubectl run "load-$i" --image=busybox:1.36 --restart=Never -- \
        /bin/sh -c 'while true; do wget -q -O /dev/null http://levy.levy.svc.cluster.local/; done'
    done
    echo "Watching the autoscaler (Ctrl+C to stop watching)"
    kubectl -n "$NS" get hpa -w
    ;;
  stop-load)
    kubectl delete pod load-1 load-2 load-3 --ignore-not-found
    ;;
  rollback)
    kubectl -n "$NS" rollout undo deployment/levy
    kubectl -n "$NS" rollout status deployment/levy --timeout=180s
    ;;
  down)
    kind delete cluster --name "$CLUSTER"
    ;;
  *)
    sed -n '2,13p' "$0"
    ;;
esac
