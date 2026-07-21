#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="$ROOT/.env"
CHECK_DIR="$ROOT/results/checks"
mkdir -p "$CHECK_DIR"

if [ ! -f "$ENV_FILE" ]; then
  echo "FEHLER: Laufdatei nicht gefunden: $ENV_FILE" >&2
  exit 2
fi

set -a
. "$ENV_FILE"
set +a

required="CLOUD_TASK_RUN_ID CLOUD_TASK_RESOURCE_PREFIX OS_AUTH_URL OS_NETWORK_NAME OS_EXTERNAL_NETWORK_NAME OS_IMAGE_NAME OS_MASTER_FLAVOR OS_WORKER_FLAVOR OS_KEYPAIR_NAME SSH_PRIVATE_KEY_PATH CLOUD_TASK_BASE_DOMAIN KEYCLOAK_FQDN CHE_FQDN ACME_EMAIL ACME_DIRECTORY_URL"
missing=0
for variable in $required; do
  value="$(printenv "$variable" || true)"
  if [ -z "$value" ] || [ "$value" = "replace-me" ]; then
    echo "FEHLER: Pflichtwert $variable fehlt oder ist ein Platzhalter." >&2
    missing=1
  fi
done

username="$(printenv OS_USERNAME || true)"
password="$(printenv OS_PASSWORD || true)"
application_credential_id="$(printenv OS_APPLICATION_CREDENTIAL_ID || true)"
application_credential_secret="$(printenv OS_APPLICATION_CREDENTIAL_SECRET || true)"
if { [ -n "$application_credential_id" ] && [ -n "$application_credential_secret" ]; }; then
  :
elif { [ -n "$username" ] && [ -n "$password" ]; }; then
  :
else
  echo "FEHLER: Entweder OS_APPLICATION_CREDENTIAL_ID plus OS_APPLICATION_CREDENTIAL_SECRET oder OS_USERNAME plus OS_PASSWORD muss gesetzt sein." >&2
  missing=1
fi

project_name="$(printenv OS_PROJECT_NAME || true)"
project_id="$(printenv OS_PROJECT_ID || true)"

for command in bash curl jq openssl openstack kubectl; do
  if ! command -v "$command" >/dev/null 2>&1; then
    echo "FEHLER: Benötigtes Werkzeug fehlt: $command" >&2
    missing=1
  fi
done

if [ ! -r "$SSH_PRIVATE_KEY_PATH" ]; then
  echo "FEHLER: SSH_PRIVATE_KEY_PATH ist nicht lesbar." >&2
  missing=1
fi

case "$KEYCLOAK_FQDN" in
  *."$CLOUD_TASK_BASE_DOMAIN") ;;
  *) echo "FEHLER: KEYCLOAK_FQDN liegt nicht unter CLOUD_TASK_BASE_DOMAIN." >&2; missing=1 ;;
esac
case "$CHE_FQDN" in
  *."$CLOUD_TASK_BASE_DOMAIN") ;;
  *) echo "FEHLER: CHE_FQDN liegt nicht unter CLOUD_TASK_BASE_DOMAIN." >&2; missing=1 ;;
esac

if [ "$missing" -ne 0 ]; then
  exit 2
fi

if ! openstack token issue >/dev/null 2>"$CHECK_DIR/preflight-openstack.stderr"; then
  echo "FEHLER: OpenStack-Anmeldung fehlgeschlagen. Details: results/checks/preflight-openstack.stderr" >&2
  exit 3
fi

quota_target="${OS_PROJECT_NAME:-${OS_PROJECT_ID:-}}"
if [ -n "$quota_target" ] && [ "$quota_target" != "replace-me" ]; then
  openstack quota show "$quota_target" -f json >"$CHECK_DIR/preflight-quota.json"
else
  openstack quota show -f json >"$CHECK_DIR/preflight-quota.json"
fi
curl --fail --silent --show-error --max-time 30 "$ACME_DIRECTORY_URL" >"$CHECK_DIR/preflight-acme-directory.json"

echo "OK: Vorprüfung erfolgreich für $CLOUD_TASK_RUN_ID."
