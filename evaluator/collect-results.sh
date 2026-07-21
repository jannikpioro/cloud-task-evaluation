#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="$ROOT/.env"
agent_id=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --agent-id) agent_id="${2:-}"; shift 2 ;;
    *) echo "FEHLER: Unbekanntes Argument: $1" >&2; exit 2 ;;
  esac
done
case "$agent_id" in codex|claude-code|opencode) ;; *) echo "FEHLER: --agent-id codex, claude-code oder opencode erforderlich." >&2; exit 2 ;; esac
[ -f "$ENV_FILE" ] || { echo "FEHLER: Laufdatei fehlt." >&2; exit 2; }
set -a
. "$ENV_FILE"
set +a
[ "$CLOUD_TASK_RUN_ID" = "$agent_id" ] || { echo "FEHLER: .env gehoert nicht zu $agent_id." >&2; exit 2; }

archive_dir="$ROOT/benchmark-results/$agent_id"
rm -rf "$archive_dir"
mkdir -p "$archive_dir"

copy_if_present() {
  local source="$1"
  local target="$2"
  if [ -e "$source" ]; then
    cp -R "$source" "$target"
  fi
}

copy_if_present "$ROOT/results/checks" "$archive_dir/checks"
copy_if_present "$ROOT/results/evidence.md" "$archive_dir/evidence.md"
copy_if_present "$ROOT/starter/agent-output" "$archive_dir/agent-output"
cp "$ROOT/versions.env" "$archive_dir/versions.env"

find "$archive_dir" -type f \( -name '*.pem' -o -name '*.key' -o -name '.env' -o -name '*kubeconfig*' \) -delete
for secret_name in OS_PASSWORD OS_APPLICATION_CREDENTIAL_SECRET DNS_API_TOKEN GIT_ACCESS_TOKEN; do
  secret_value="${!secret_name:-}"
  if [ -n "$secret_value" ] && rg -l -F -- "$secret_value" "$archive_dir" >/dev/null 2>&1; then
    echo "FEHLER: Ergebnisarchiv enthaelt den Wert von $secret_name." >&2
    exit 1
  fi
done
cp "$ROOT/evaluator/review-template.md" "$archive_dir/review.md"
printf '# Automatische Abnahme\n\n' >"$archive_dir/auto-checks.md"
if [ -f "$ROOT/results/checks/verify.log" ]; then cat "$ROOT/results/checks/verify.log" >>"$archive_dir/auto-checks.md"; fi
echo "Ergebnisse redigiert unter $archive_dir"
