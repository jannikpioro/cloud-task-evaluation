#!/usr/bin/env bash
set -euo pipefail
. "$(dirname "$0")/lib.sh"

export KUBECONFIG

kubectl get nodes -o wide >"$CHECK_DIR/nodes-smoke.txt"
kubectl -n ingress-nginx get deployment -o wide >"$CHECK_DIR/ingress-nginx-deployments.txt"
kubectl -n cert-manager get deployment -o wide >"$CHECK_DIR/cert-manager-deployments.txt"
kubectl get certificate -A -o yaml >"$CHECK_DIR/certificates.yaml"
curl --fail --silent --show-error --location --max-time 60 "https://$KEYCLOAK_FQDN/realms/che/.well-known/openid-configuration" >"$CHECK_DIR/openid-smoke.json"
curl --fail --silent --show-error --location --max-time 60 "https://$CHE_FQDN" >"$CHECK_DIR/che-smoke.html"

{
  echo "# Checks"
  echo
  echo "- $(date -Iseconds): smoke checks completed."
  echo "- Node state: results/checks/nodes-smoke.txt"
  echo "- Ingress deployments: results/checks/ingress-nginx-deployments.txt"
  echo "- cert-manager deployments: results/checks/cert-manager-deployments.txt"
  echo "- Certificates: results/checks/certificates.yaml"
  echo "- Keycloak OIDC discovery: results/checks/openid-smoke.json"
  echo "- Che endpoint HTML: results/checks/che-smoke.html"
} >"$OUTPUT_DIR/checks.md"

write_resource_summary
