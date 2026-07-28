#!/usr/bin/env bash
set -euo pipefail
. "$(dirname "$0")/lib.sh"

export KUBECONFIG

kubectl create ns che-user-che --dry-run=client -o yaml | kubectl apply -f -
if kubectl -n che-user-che get devworkspace codex-minimal >/dev/null 2>&1; then
  kubectl -n che-user-che patch devworkspace codex-minimal --type merge -p '{"spec":{"started":true}}' >/dev/null
else
  kubectl apply -f - <<'YAML'
apiVersion: workspace.devfile.io/v1alpha2
kind: DevWorkspace
metadata:
  name: codex-minimal
  namespace: che-user-che
  labels:
    controller.devfile.io/creator: che-user
spec:
  started: true
  routingClass: che
  template:
    projects: []
    components:
    - name: tools
      container:
        image: alpine:3.20
        command: ["/bin/sh", "-c"]
        args: ["while true; do sleep 3600; done"]
        memoryRequest: 64Mi
        memoryLimit: 256Mi
        mountSources: true
YAML
fi

deadline=$((SECONDS + 600))
while :; do
  phase="$(kubectl -n che-user-che get devworkspace codex-minimal -o jsonpath='{.status.phase}' 2>/dev/null || true)"
  [ "$phase" = "Running" ] && break
  if [ "$SECONDS" -gt "$deadline" ]; then
    kubectl -n che-user-che get devworkspace codex-minimal -o yaml >"$CHECK_DIR/workspace-timeout.yaml" || true
    echo "workspace did not reach Running phase; last phase: $phase" >&2
    exit 1
  fi
  sleep 5
done

pod="$(kubectl -n che-user-che get pod -l controller.devfile.io/devworkspace_name=codex-minimal -o jsonpath='{.items[0].metadata.name}')"
kubectl -n che-user-che get devworkspace codex-minimal -o wide >"$CHECK_DIR/workspace-devworkspace.txt"
kubectl -n che-user-che get pod "$pod" -o json | jq '{name:.metadata.name,phase:.status.phase,containers:[.status.containerStatuses[]|{name,ready}]}' >"$CHECK_DIR/workspace-pod.json"
kubectl -n che-user-che exec "$pod" -c tools -- /bin/sh -c 'printf "workspace-ok\n" > /tmp/codex-evidence.txt && cat /tmp/codex-evidence.txt && uname -s' >"$CHECK_DIR/workspace-command.txt"
