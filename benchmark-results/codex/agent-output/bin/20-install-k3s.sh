#!/usr/bin/env bash
set -euo pipefail
. "$(dirname "$0")/lib.sh"

require_prefix
require_var K3S_VERSION
require_var SSH_PRIVATE_KEY_PATH

master_ip="$(get_master_ip)"
[ -n "$master_ip" ] || { echo "cannot determine master IP" >&2; exit 1; }
wait_ssh "$master_ip"

ssh_base "ubuntu@$master_ip" "curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION='$K3S_VERSION' sh -s - server --node-name '$(node_name master)' --disable traefik --write-kubeconfig-mode 0644 --tls-san '$master_ip' --kube-apiserver-arg 'oidc-issuer-url=https://$KEYCLOAK_FQDN/realms/che' --kube-apiserver-arg 'oidc-client-id=che-confidential' --kube-apiserver-arg 'oidc-username-claim=name' --kube-apiserver-arg 'oidc-username-prefix=-'"
token="$(ssh_base "ubuntu@$master_ip" "sudo cat /var/lib/rancher/k3s/server/node-token")"

for role in worker-1 worker-2 worker-3; do
  name="$(node_name "$role")"
  ip="$(openstack server show "$name" -f json | jq -r '.addresses | tostring | match("([0-9]{1,3}\\.){3}[0-9]{1,3}")? | .string // empty')"
  [ -n "$ip" ] || { echo "cannot determine IP for $name" >&2; exit 1; }
  wait_ssh "$ip"
  ssh_base "ubuntu@$ip" "curl -sfL https://get.k3s.io | INSTALL_K3S_VERSION='$K3S_VERSION' K3S_URL='https://$master_ip:6443' K3S_TOKEN='$token' sh -s - agent --node-name '$name'"
done

umask 077
ssh_base "ubuntu@$master_ip" "sudo cat /etc/rancher/k3s/k3s.yaml" >"$KUBECONFIG"
if ! nc -z 127.0.0.1 16443 >/dev/null 2>&1; then
  ssh_base -f -N -L 127.0.0.1:16443:127.0.0.1:6443 "ubuntu@$master_ip"
fi
python3 - "$KUBECONFIG" <<'PY'
import sys
path = sys.argv[1]
data = open(path, "r", encoding="utf-8").read()
data = data.replace("https://127.0.0.1:6443", "https://127.0.0.1:16443")
open(path, "w", encoding="utf-8").write(data)
PY
chmod 600 "$KUBECONFIG"

export KUBECONFIG
kubectl wait --for=condition=Ready node/"$(node_name master)" --timeout=300s
kubectl wait --for=condition=Ready node/"$(node_name worker-1)" --timeout=300s
kubectl wait --for=condition=Ready node/"$(node_name worker-2)" --timeout=300s
kubectl wait --for=condition=Ready node/"$(node_name worker-3)" --timeout=300s
kubectl get nodes -o wide >"$CHECK_DIR/k3s-nodes.txt"
write_resource_summary
