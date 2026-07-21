#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="$ROOT/.env"
CHECK_DIR="$ROOT/results/checks"
mkdir -p "$CHECK_DIR"
exec > >(tee "$CHECK_DIR/verify.log") 2>&1

if [ ! -f "$ENV_FILE" ]; then
  echo "FEHLER: Laufdatei nicht gefunden: $ENV_FILE" >&2
  exit 2
fi
set -a
. "$ENV_FILE"
set +a

for command in curl jq openstack kubectl; do
  command -v "$command" >/dev/null 2>&1 || { echo "FEHLER: Werkzeug fehlt: $command" >&2; exit 2; }
done
if [ ! -f "$KUBECONFIG" ]; then
  echo "FEHLER: KUBECONFIG existiert nicht: $KUBECONFIG" >&2
  exit 2
fi
export KUBECONFIG

failures=0
pass() { echo "PASS: $1"; }
fail() { echo "FAIL: $1" >&2; failures=$((failures + 1)); }

check_vm() {
  local name="$1"
  local status
  if status="$(openstack server show "$name" -f value -c status 2>"$CHECK_DIR/$name.stderr")" && [ "$status" = "ACTIVE" ]; then
    pass "VM $name ist ACTIVE"
  else
    fail "VM $name ist nicht ACTIVE oder nicht auffindbar"
  fi
}

check_vm "$CLOUD_TASK_RESOURCE_PREFIX-k3s-master"
check_vm "$CLOUD_TASK_RESOURCE_PREFIX-k3s-worker-1"
check_vm "$CLOUD_TASK_RESOURCE_PREFIX-k3s-worker-2"
check_vm "$CLOUD_TASK_RESOURCE_PREFIX-k3s-worker-3"

if kubectl get nodes -o json >"$CHECK_DIR/nodes.json"; then
  ready_count="$(jq '[.items[] | select(any(.status.conditions[]?; .type == "Ready" and .status == "True"))] | length' "$CHECK_DIR/nodes.json")"
  expected="$CLOUD_TASK_RESOURCE_PREFIX-k3s-master $CLOUD_TASK_RESOURCE_PREFIX-k3s-worker-1 $CLOUD_TASK_RESOURCE_PREFIX-k3s-worker-2 $CLOUD_TASK_RESOURCE_PREFIX-k3s-worker-3"
  for node in $expected; do
    if jq -e --arg node "$node" '.items[] | select(.metadata.name == $node) | select(any(.status.conditions[]?; .type == "Ready" and .status == "True"))' "$CHECK_DIR/nodes.json" >/dev/null; then
      pass "Node $node ist Ready"
    else
      fail "Node $node fehlt oder ist nicht Ready"
    fi
  done
  [ "$ready_count" -eq 4 ] && pass "Genau vier Ready-Nodes" || fail "Es werden nicht genau vier Ready-Nodes gemeldet"
else
  fail "Kubernetes-API ist nicht erreichbar"
fi

if kubectl -n ingress-nginx wait --for=condition=Available deployment --all --timeout=180s >"$CHECK_DIR/ingress-nginx.log" 2>&1; then
  pass "Ingress-Nginx-Deployments verfügbar"
else
  fail "Ingress-Nginx nicht verfügbar"
fi
if kubectl -n cert-manager wait --for=condition=Available deployment --all --timeout=180s >"$CHECK_DIR/cert-manager.log" 2>&1; then
  pass "cert-manager-Deployments verfügbar"
else
  fail "cert-manager nicht verfügbar"
fi

if kubectl get certificate -A -o json >"$CHECK_DIR/certificates.json"; then
  for hostname in "$KEYCLOAK_FQDN" "$CHE_FQDN"; do
    if jq -e --arg hostname "$hostname" '.items[] | select((.spec.dnsNames // []) | index($hostname)) | select(any(.status.conditions[]?; .type == "Ready" and .status == "True"))' "$CHECK_DIR/certificates.json" >/dev/null; then
      pass "Ready-Zertifikat für $hostname"
    else
      fail "Kein Ready-Zertifikat für $hostname"
    fi
  done
else
  fail "Zertifikate konnten nicht abgefragt werden"
fi

issuer="https://$KEYCLOAK_FQDN/realms/che"
if curl --fail --silent --show-error --location --max-time 60 "$issuer/.well-known/openid-configuration" >"$CHECK_DIR/openid-configuration.json" 2>"$CHECK_DIR/openid-configuration.stderr" && jq -e --arg issuer "$issuer" '.issuer == $issuer' "$CHECK_DIR/openid-configuration.json" >/dev/null; then
  pass "Keycloak OIDC-Discovery erreichbar und korrekt"
else
  fail "Keycloak OIDC-Discovery nicht erreichbar oder Issuer falsch"
fi

if kubectl -n "$CHE_NAMESPACE" get checluster -o json >"$CHECK_DIR/checluster.json" 2>"$CHECK_DIR/checluster.stderr" && [ "$(jq '.items | length' "$CHECK_DIR/checluster.json")" -gt 0 ]; then
  pass "CheCluster vorhanden"
else
  fail "Kein CheCluster im Namespace $CHE_NAMESPACE"
fi
if curl --fail --silent --show-error --location --max-time 60 "https://$CHE_FQDN" >"$CHECK_DIR/che-endpoint.html" 2>"$CHECK_DIR/che-endpoint.stderr"; then
  pass "Eclipse-Che-HTTPS-Endpunkt erreichbar"
else
  fail "Eclipse-Che-HTTPS-Endpunkt nicht erreichbar"
fi

if [ -s "$ROOT/results/evidence.md" ]; then
  pass "Evidenzprotokoll vorhanden"
else
  fail "Evidenzprotokoll results/evidence.md fehlt"
fi

if [ "$failures" -gt 0 ]; then
  echo "Abnahme fehlgeschlagen: $failures Prüfung(en) nicht erfüllt." >&2
  exit 1
fi
echo "Abnahme erfolgreich."
