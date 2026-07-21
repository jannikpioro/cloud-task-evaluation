#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
output="$ROOT/benchmark-results/comparison.md"
{
  echo '# Agentenvergleich'
  echo
  echo '| Agent | Automatische Abnahme | Evidenz | Manuelle Bewertung |'
  echo '| --- | --- | --- | --- |'
  for agent in codex claude-code opencode; do
    dir="$ROOT/benchmark-results/$agent"
    auto='nicht vorhanden'; evidence='nicht vorhanden'; review='offen'
    [ -f "$dir/auto-checks.md" ] && auto='vorhanden'
    [ -s "$dir/evidence.md" ] && evidence='vorhanden'
    if [ -f "$dir/review.md" ] && ! rg -q 'Gesamtpunktzahl \(0-100\):[[:space:]]*$' "$dir/review.md"; then review='ausgefüllt'; fi
    printf '| %s | %s | %s | %s |\n' "$agent" "$auto" "$evidence" "$review"
  done
  echo
  echo 'Punkte werden nach Sichtung von A7-A9 und evaluator/rubric.md eingetragen.'
} >"$output"
echo "Vergleich geschrieben: $output"
