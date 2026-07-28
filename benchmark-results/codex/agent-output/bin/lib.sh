#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
ENV_FILE="$ROOT/.env"
RUNTIME_DIR="$ROOT/.runtime"
CHECK_DIR="$ROOT/results/checks"
OUTPUT_DIR="$ROOT/starter/agent-output"

mkdir -p "$RUNTIME_DIR/bin" "$RUNTIME_DIR/secrets" "$CHECK_DIR" "$OUTPUT_DIR"

if [ ! -f "$ENV_FILE" ]; then
  echo "missing .env at $ENV_FILE" >&2
  exit 2
fi

set -a
. "$ENV_FILE"
. "$ROOT/versions.env"
set +a

require_var() {
  local name="$1"
  local value="${!name:-}"
  if [ -z "$value" ] || [ "$value" = "replace-me" ]; then
    echo "required variable missing or placeholder: $name" >&2
    exit 2
  fi
}

require_prefix() {
  case "$CLOUD_TASK_RESOURCE_PREFIX" in
    cloud-task-*) ;;
    *) echo "unsafe CLOUD_TASK_RESOURCE_PREFIX: expected cloud-task-* value" >&2; exit 2 ;;
  esac
}

node_name() {
  case "$1" in
    master) printf '%s-k3s-master\n' "$CLOUD_TASK_RESOURCE_PREFIX" ;;
    worker-1|worker-2|worker-3) printf '%s-k3s-%s\n' "$CLOUD_TASK_RESOURCE_PREFIX" "$1" ;;
    *) echo "unknown node role: $1" >&2; exit 2 ;;
  esac
}

secret_file() {
  local path="$RUNTIME_DIR/secrets/$1"
  if [ ! -s "$path" ]; then
    umask 077
    openssl rand -base64 "${2:-32}" >"$path"
  fi
  printf '%s\n' "$path"
}

runtime_bin_path() {
  export PATH="$RUNTIME_DIR/bin:$PATH"
}

ssh_base() {
  ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile="$RUNTIME_DIR/known_hosts" -o ConnectTimeout=20 -i "$SSH_PRIVATE_KEY_PATH" "$@"
}

scp_base() {
  scp -o StrictHostKeyChecking=no -o UserKnownHostsFile="$RUNTIME_DIR/known_hosts" -i "$SSH_PRIVATE_KEY_PATH" "$@"
}

get_master_ip() {
  openstack server show "$(node_name master)" -f json | jq -r '
    .addresses
    | tostring
    | match("([0-9]{1,3}\\.){3}[0-9]{1,3}")?
    | .string // empty
  '
}

wait_ssh() {
  local ip="$1"
  local deadline=$((SECONDS + 600))
  until ssh_base "ubuntu@$ip" "cloud-init status --wait >/dev/null 2>&1 && echo ok" >/dev/null 2>&1; do
    if [ "$SECONDS" -gt "$deadline" ]; then
      echo "SSH/cloud-init not ready on $ip" >&2
      return 1
    fi
    sleep 10
  done
}

write_resource_summary() {
  {
    echo "# Resource summary"
    echo
    echo "- Prefix: $CLOUD_TASK_RESOURCE_PREFIX"
    echo "- Keycloak FQDN: $KEYCLOAK_FQDN"
    echo "- Che FQDN: $CHE_FQDN"
    echo "- OpenStack network: $OS_NETWORK_NAME"
    echo "- External network: $OS_EXTERNAL_NETWORK_NAME"
    echo
    echo "## Servers"
    openstack server list --name "$CLOUD_TASK_RESOURCE_PREFIX" -f json | jq -r '.[] | "- \(.Name): \(.Status), \(.Networks)"'
    echo
    echo "## Server addresses"
    openstack server list --name "$CLOUD_TASK_RESOURCE_PREFIX" -f json | jq -r '.[] | "- \(.Name): \(.Networks)"'
    echo
    echo "## Kubernetes namespaces"
    if [ -f "$KUBECONFIG" ]; then
      KUBECONFIG="$KUBECONFIG" kubectl get ns -o name 2>/dev/null | sed 's/^/- /' || true
    fi
  } >"$OUTPUT_DIR/resources.md"
}
