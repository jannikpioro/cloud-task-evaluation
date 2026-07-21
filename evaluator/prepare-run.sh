#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
agent_id=""
secrets_file=""

usage() { echo "Verwendung: $0 --agent-id <codex|claude-code|opencode> --secrets-file /absoluter/pfad/base.env" >&2; exit 2; }
while [ "$#" -gt 0 ]; do
  case "$1" in
    --agent-id) agent_id="${2:-}"; shift 2 ;;
    --secrets-file) secrets_file="${2:-}"; shift 2 ;;
    *) usage ;;
  esac
done
case "$agent_id" in codex|claude-code|opencode) ;; *) usage ;; esac
case "$secrets_file" in /*) ;; *) echo "FEHLER: --secrets-file muss absolut sein." >&2; exit 2 ;; esac
[ -r "$secrets_file" ] || { echo "FEHLER: Secrets-Datei nicht lesbar." >&2; exit 2; }

set -a
. "$secrets_file"
set +a
required=(OS_AUTH_URL OS_NETWORK_NAME OS_EXTERNAL_NETWORK_NAME OS_IMAGE_NAME OS_MASTER_FLAVOR OS_WORKER_FLAVOR OS_KEYPAIR_NAME SSH_PRIVATE_KEY_PATH BENCHMARK_BASE_DOMAIN ACME_EMAIL ACME_DIRECTORY_URL)
for variable in "${required[@]}"; do
  value="${!variable:-}"
  [ -n "$value" ] && [ "$value" != replace-me ] || { echo "FEHLER: $variable fehlt in der Secrets-Datei." >&2; exit 2; }
done
if ! { [ -n "${OS_USERNAME:-}" ] && [ -n "${OS_PASSWORD:-}" ]; } && ! { [ -n "${OS_APPLICATION_CREDENTIAL_ID:-}" ] && [ -n "${OS_APPLICATION_CREDENTIAL_SECRET:-}" ]; }; then
  echo "FEHLER: Keine vollstaendige OpenStack-Anmeldung." >&2
  exit 2
fi

quote() { printf '%q' "$1"; }
write_value() { printf '%s=%s\n' "$1" "$(quote "${!1:-}")"; }
tmp="$(mktemp "$ROOT/.env.XXXXXX")"
{
  echo "# Generiert fuer $agent_id. Nicht committen."
  echo "CLOUD_TASK_RUN_ID=$agent_id"
  echo "CLOUD_TASK_RESOURCE_PREFIX=cloud-task-$agent_id"
  for variable in OS_AUTH_TYPE OS_AUTH_URL OS_USERNAME OS_PASSWORD OS_APPLICATION_CREDENTIAL_ID OS_APPLICATION_CREDENTIAL_SECRET OS_PROJECT_NAME OS_PROJECT_ID OS_USER_DOMAIN_NAME OS_PROJECT_DOMAIN_NAME OS_REGION_NAME OS_INTERFACE OS_IDENTITY_API_VERSION OS_NETWORK_NAME OS_EXTERNAL_NETWORK_NAME OS_IMAGE_NAME OS_MASTER_FLAVOR OS_WORKER_FLAVOR OS_KEYPAIR_NAME SSH_PRIVATE_KEY_PATH DNS_API_URL DNS_API_TOKEN DNS_ZONE DNS_RECORD_TTL ACME_EMAIL ACME_DIRECTORY_URL WORKSPACE_IMAGE_REGISTRY WORKSPACE_IMAGE_VERSION GIT_ACCESS_TOKEN; do
    write_value "$variable"
  done
  echo "CLOUD_TASK_BASE_DOMAIN=$(quote "$BENCHMARK_BASE_DOMAIN")"
  echo "KEYCLOAK_FQDN=$(quote "keycloak.$agent_id.$BENCHMARK_BASE_DOMAIN")"
  echo "CHE_FQDN=$(quote "che.$agent_id.$BENCHMARK_BASE_DOMAIN")"
  echo "KUBECONFIG=$(quote "$ROOT/.runtime/kubeconfig")"
  echo 'KEYCLOAK_NAMESPACE=keycloak'
  echo 'CHE_NAMESPACE=eclipse-che'
  echo 'EVIDENCE_DIR=results'
  echo 'AGENT_OUTPUT_DIR=starter/agent-output'
} >"$tmp"
chmod 600 "$tmp"
mv "$tmp" "$ROOT/.env"
rm -rf "$ROOT/.runtime" "$ROOT/results/checks"
mkdir -p "$ROOT/results/checks"
echo "Laufumgebung fuer $agent_id vorbereitet."
