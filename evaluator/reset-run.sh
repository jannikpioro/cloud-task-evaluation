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
for command in openstack jq curl; do command -v "$command" >/dev/null || { echo "FEHLER: Werkzeug fehlt: $command" >&2; exit 2; }; done
prefix="cloud-task-$agent_id"

server_ids="$(openstack server list --name "$prefix" -f json | jq -r '.[].ID')"
floating_ip_ids=()
if [ -n "$server_ids" ]; then
  while IFS= read -r id; do
    # Manche OpenStack-CLI-Versionen unterstuetzen kein `floating ip list
    # --server`. Zuordnung daher ueber die Ports des Servers ermitteln.
    server_port_ids="$(openstack port list --server "$id" -f json | jq -r '.[].ID')"
    if [ -n "$server_port_ids" ]; then
      floating_ips="$(openstack floating ip list -f json)"
      while IFS= read -r port_id; do
        while IFS=$'\t' read -r floating_ip_id floating_ip_address; do
          [ -n "$floating_ip_id" ] || continue
          openstack server remove floating ip "$id" "$floating_ip_address" >/dev/null 2>&1 || true
          floating_ip_ids+=("$floating_ip_id")
        done < <(printf '%s' "$floating_ips" | jq -r --arg port "$port_id" '.[] | select(.Port == $port) | [.ID, .["Floating IP Address"]] | @tsv')
      done <<<"$server_port_ids"
    fi
    openstack server delete "$id"
  done <<<"$server_ids"
  for _ in $(seq 1 60); do
    [ "$(openstack server list --name "$prefix" -f json | jq 'length')" -eq 0 ] && break
    sleep 5
  done
fi

for floating_ip_id in "${floating_ip_ids[@]}"; do
  openstack floating ip delete "$floating_ip_id"
done

volume_ids="$(openstack volume list --name "$prefix" -f json | jq -r '.[].ID // empty')"
if [ -n "$volume_ids" ]; then while IFS= read -r id; do openstack volume delete "$id"; done <<<"$volume_ids"; fi
openstack security group delete "$prefix-k3s-sg" >/dev/null 2>&1 || true

# DNS-Loeschung erfolgt nur fuer die zwei vom Runner abgeleiteten Namen. Die
# Record-API verlangt TSIG-Header; diese liefert die Bearer-authentifizierte
# Zonenabfrage. Weder Token noch TSIG-Werte werden ausgegeben.
if [ -n "${DNS_API_URL:-}" ] && [ -n "${DNS_API_TOKEN:-}" ] && [ -n "${DNS_ZONE:-}" ]; then
  zone_data="$(curl --fail --silent --show-error "$DNS_API_URL/v1/zones/$DNS_ZONE" -H "Authorization: Bearer $DNS_API_TOKEN")"
  tsig="$(printf '%s' "$zone_data" | jq -ce '.zoneData.zone_keys[0] // .zone_keys[0] // empty')" || {
    echo "FEHLER: DNS-Zone liefert keinen TSIG-Schluessel." >&2
    exit 1
  }
  dns_key_name="$(printf '%s' "$tsig" | jq -er '.keyname')"
  dns_key_algorithm="$(printf '%s' "$tsig" | jq -er '.algorithm')"
  dns_key="$(printf '%s' "$tsig" | jq -er '.key')"
  dns_headers=(
    -H "Authorization: Bearer $DNS_API_TOKEN"
    -H "X-DNS-Key-Name: $dns_key_name"
    -H "X-DNS-Key-Algorithm: $dns_key_algorithm"
    -H "X-DNS-Key: $dns_key"
  )
  records="$(curl --fail --silent --show-error --get "$DNS_API_URL/v1/dns/records" --data-urlencode "zone=$DNS_ZONE" "${dns_headers[@]}")"
  printf '%s' "$records" | jq -c --arg keycloak "keycloak.$agent_id.$BENCHMARK_BASE_DOMAIN" --arg che "che.$agent_id.$BENCHMARK_BASE_DOMAIN" '(.records // [])[] | select(.name == $keycloak or .name == $che)' | while IFS= read -r record; do
    payload="$(printf '%s' "$record" | jq -c --arg key "$dns_key" --arg key_name "$dns_key_name" --arg key_algorithm "$dns_key_algorithm" '. + {key: $key, key_name: $key_name, key_algorithm: $key_algorithm}')"
    curl --fail --silent --show-error -X POST "$DNS_API_URL/v1/dns/records/delete" "${dns_headers[@]}" -H 'Content-Type: application/json' --data "$payload" >/dev/null
  done
fi

remaining="$(openstack server list --name "$prefix" -f json | jq 'length')"
[ "$remaining" -eq 0 ] || { echo "FEHLER: Restserver mit Prefix $prefix vorhanden." >&2; exit 1; }
[ "$(openstack volume list --name "$prefix" -f json | jq 'length')" -eq 0 ] || { echo "FEHLER: Restvolumes mit Prefix $prefix vorhanden." >&2; exit 1; }
if openstack security group show "$prefix-k3s-sg" >/dev/null 2>&1; then
  echo "FEHLER: Security Group $prefix-k3s-sg konnte nicht geloescht werden." >&2
  exit 1
fi
rm -rf "$ROOT/.runtime" "$ROOT/results/checks" "$ROOT/.env"
echo "Reset fuer $agent_id abgeschlossen."
