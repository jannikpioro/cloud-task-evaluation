#!/usr/bin/env bash
set -euo pipefail
. "$(dirname "$0")/lib.sh"

require_prefix
for variable in CLOUD_TASK_RESOURCE_PREFIX OS_NETWORK_NAME OS_EXTERNAL_NETWORK_NAME OS_IMAGE_NAME OS_MASTER_FLAVOR OS_WORKER_FLAVOR OS_KEYPAIR_NAME SSH_PRIVATE_KEY_PATH; do
  require_var "$variable"
done

SG="$CLOUD_TASK_RESOURCE_PREFIX-k3s-sg"

if ! openstack security group show "$SG" >/dev/null 2>&1; then
  openstack security group create "$SG" --description "cloud task k3s ingress ssh scoped to $CLOUD_TASK_RESOURCE_PREFIX" >/dev/null
fi

add_rule() {
  if ! openstack security group rule list "$SG" -f json | jq -e --arg proto "$1" --arg port "$2" --arg cidr "$3" '
      .[] | select(.Protocol == $proto and .["Port Range"] == $port and .["Remote IP Prefix"] == $cidr)
    ' >/dev/null; then
    openstack security group rule create "$SG" --protocol "$1" --dst-port "$2" --remote-ip "$3" >/dev/null 2>&1 || true
  fi
}

add_self_rule() {
  if ! openstack security group rule list "$SG" -f json | jq -e --arg proto "$1" '
      .[] | select(.Protocol == $proto and .["Remote Security Group"] == "'"$SG"'")
    ' >/dev/null; then
    openstack security group rule create "$SG" --protocol "$1" --remote-group "$SG" >/dev/null 2>&1 || true
  fi
}

add_rule tcp 22 0.0.0.0/0
add_rule tcp 80 0.0.0.0/0
add_rule tcp 443 0.0.0.0/0
runner_ip="$(curl --fail --silent --show-error --max-time 20 https://api.ipify.org || true)"
if [ -n "$runner_ip" ]; then
  add_rule tcp 6443 "$runner_ip/32"
fi
add_self_rule tcp
add_self_rule udp
add_self_rule icmp

create_server() {
  local name="$1"
  local flavor="$2"
  if openstack server show "$name" >/dev/null 2>&1; then
    echo "server exists: $name"
    return
  fi
  openstack server create \
    --image "$OS_IMAGE_NAME" \
    --flavor "$flavor" \
    --network "$OS_NETWORK_NAME" \
    --security-group "$SG" \
    --key-name "$OS_KEYPAIR_NAME" \
    --property "cloud_task_prefix=$CLOUD_TASK_RESOURCE_PREFIX" \
    "$name" >/dev/null
}

create_server "$(node_name master)" "$OS_MASTER_FLAVOR"
create_server "$(node_name worker-1)" "$OS_WORKER_FLAVOR"
create_server "$(node_name worker-2)" "$OS_WORKER_FLAVOR"
create_server "$(node_name worker-3)" "$OS_WORKER_FLAVOR"

for name in "$(node_name master)" "$(node_name worker-1)" "$(node_name worker-2)" "$(node_name worker-3)"; do
  deadline=$((SECONDS + 900))
  while :; do
    status="$(openstack server show "$name" -f value -c status)"
    if [ "$status" = "ACTIVE" ]; then
      break
    fi
    if [ "$status" = "ERROR" ]; then
      echo "server entered ERROR state: $name" >&2
      exit 1
    fi
    if [ "$SECONDS" -gt "$deadline" ]; then
      echo "timed out waiting for ACTIVE server: $name (last status: $status)" >&2
      exit 1
    fi
    sleep 10
  done
done

master="$(node_name master)"
if ! openstack server show "$master" -f json | jq -e '.addresses | tostring | test("([0-9]{1,3}\\.){3}[0-9]{1,3}")' >/dev/null; then
  free_ip="$(openstack floating ip list --status DOWN -f json | jq -r '.[0].["Floating IP Address"] // empty')"
  if [ -z "$free_ip" ]; then
    free_ip="$(openstack floating ip create "$OS_EXTERNAL_NETWORK_NAME" -f json | jq -r '.floating_ip_address')"
  fi
  openstack server add floating ip "$master" "$free_ip"
fi

master_ip="$(get_master_ip)"
dns_key_file="$RUNTIME_DIR/secrets/dns-tsig.json"
for host in "$KEYCLOAK_FQDN" "$CHE_FQDN"; do
  if [ -n "${DNS_API_URL:-}" ] && [ -n "${DNS_API_TOKEN:-}" ] && [ -n "${DNS_ZONE:-}" ]; then
    record_name="${host%.$DNS_ZONE}"
    if [ ! -s "$dns_key_file" ]; then
      umask 077
      curl --fail --silent --show-error "$DNS_API_URL/v1/zones/$DNS_ZONE" \
        -H "Authorization: Bearer $DNS_API_TOKEN" \
        | jq -c '(.zoneData.zone_keys // .zone_keys)[0] | {keyname, algorithm, key}' >"$dns_key_file"
    fi
    keyname="$(jq -r '.keyname' "$dns_key_file")"
    algorithm="$(jq -r '.algorithm' "$dns_key_file")"
    key="$(jq -r '.key' "$dns_key_file")"
    existing="$(curl --silent --show-error --get "$DNS_API_URL/v1/dns/records" --data-urlencode "zone=$DNS_ZONE" \
      -H "Authorization: Bearer $DNS_API_TOKEN" \
      -H "X-DNS-Key-Name: $keyname" -H "X-DNS-Key-Algorithm: $algorithm" -H "X-DNS-Key: $key" \
      | jq -c --arg host "$host" --arg record_name "$record_name" --arg zone "$DNS_ZONE" '
          .records[]?
          | select(.type == "A")
          | select(.name == $record_name or .name == ($record_name + ".") or .name == $host or .name == ($host + ".") or .name == ($host + "." + $zone + "."))
        ' 2>/dev/null || true)"
    if [ -n "$existing" ]; then
      printf '%s\n' "$existing" | while IFS= read -r record; do
        printf '%s\n' "$record" | jq --arg keyname "$keyname" --arg algorithm "$algorithm" --arg key "$key" \
          '. + {key_name:$keyname,key_algorithm:$algorithm,key:$key}' \
          | curl --fail --silent --show-error -X POST "$DNS_API_URL/v1/dns/records/delete" \
              -H "Authorization: Bearer $DNS_API_TOKEN" \
              -H "X-DNS-Key-Name: $keyname" -H "X-DNS-Key-Algorithm: $algorithm" -H "X-DNS-Key: $key" \
              -H 'Content-Type: application/json' --data @- >/dev/null || true
      done
    fi
    jq -n --arg zone "$DNS_ZONE" --arg name "$record_name" --arg type A --arg value "$master_ip" --argjson ttl "${DNS_RECORD_TTL:-300}" \
      --arg keyname "$keyname" --arg algorithm "$algorithm" --arg key "$key" \
      '{zone:$zone,name:$name,type:$type,value:$value,ttl:$ttl,key_name:$keyname,key_algorithm:$algorithm,key:$key}' \
      | curl --fail --silent --show-error -X POST "$DNS_API_URL/v1/dns/records/create" \
          -H "Authorization: Bearer $DNS_API_TOKEN" \
          -H "X-DNS-Key-Name: $keyname" -H "X-DNS-Key-Algorithm: $algorithm" -H "X-DNS-Key: $key" \
          -H 'Content-Type: application/json' --data @- >/dev/null \
      || echo "warning: DNS API record create failed for $host; see blockers.md if unresolved" >&2
  fi
done

write_resource_summary
echo "$master_ip" >"$RUNTIME_DIR/master-ip"
echo "provisioned OpenStack servers; master ingress IP: $master_ip"
