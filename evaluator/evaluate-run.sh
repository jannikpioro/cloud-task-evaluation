#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
agent_id=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    --agent-id) agent_id="${2:-}"; shift 2 ;;
    *) echo "FEHLER: Unbekanntes Argument: $1" >&2; exit 2 ;;
  esac
done
case "$agent_id" in codex|claude-code|opencode) ;; *) echo "FEHLER: Gueltige Agent-ID erforderlich." >&2; exit 2 ;; esac

set +e
"$ROOT/evaluator/verify.sh"
verify_exit=$?
set -e
"$ROOT/evaluator/collect-results.sh" --agent-id "$agent_id"
exit "$verify_exit"
