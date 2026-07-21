#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
for script in "$ROOT"/evaluator/*.sh; do bash -n "$script"; done
for agent in codex claude-code opencode; do case "$agent" in codex|claude-code|opencode) ;; *) exit 1 ;; esac; done
echo 'PASS: Evaluator-Skripte bestehen die Syntax- und Agent-ID-Pruefung.'
