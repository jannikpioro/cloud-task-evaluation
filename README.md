# Cloud-Task Evaluation

Dieses Repository ist eine neutrale, reproduzierbare Benchmark-Baseline fuer drei
Coding Agents: `codex`, `claude-code` und `opencode`. Jeder Agent loest dieselbe
OpenStack-, K3s-, Keycloak- und Eclipse-Che-Aufgabe auf einem eigenen Branch vom
unveraenderten `main`.

Das Repository enthaelt die neutrale Baseline mit Aufgabenstellung, Vorgaben,
offener Prueflogik, Bewertungsrubrik und der DNS-API-Beschreibung unter
[docs/dynamic-zones-api.md](docs/dynamic-zones-api.md) sowie optionale oeffentliche
Workspace-Beispiele unter [docs/public-workspace-devfiles.md](docs/public-workspace-devfiles.md).
Es enthaelt keine Zugangsdaten,
Referenzloesung, Workspace-Images oder historische Laufergebnisse. Historische
Agentenlaeufe werden ausschliesslich auf den jeweiligen Ergebnis-Branches
archiviert und gehoeren nicht zur neutralen Baseline auf `main`.

## Verwendung als Bachelorarbeitsanhang

Der Branch `main` ist als eigenstaendiger Repository-Anhang zur Bachelorarbeit
vorgesehen. Er dokumentiert das Benchmark-Design, die Aufgabenstellung und die
reproduzierbare Evaluations- und Abnahmelogik; er ist keine Referenzloesung fuer
die Cloud-Aufgabe.

Die konkreten Agentenartefakte und Laufnachweise werden getrennt betrachtet.
Ein auf einem Agenten-Branch dokumentierter externer Fehler, etwa ein Problem
der ACME-CA, ist kein erfolgreicher Funktionsnachweis der Baseline und darf in
der Arbeit nur als Ergebnis bzw. Einschraenkung des jeweiligen Laufs bezeichnet
werden.

Vor der Weitergabe als Archiv muss insbesondere geprueft werden, dass der
Export aus `main` stammt, der Git-Arbeitsstand sauber ist und keine lokale
`.env`, `.runtime/`, Kubeconfigs, privaten Schluessel oder Rohdaten enthalten
sind. Die technischen Selbsttests koennen mit folgenden Befehlen wiederholt
werden:

~~~sh
for script in evaluator/*.sh; do bash -n "$script" || exit 1; done
./evaluator/test-scripts.sh
~~~

## Rollen

- **Evaluator:** verwaltet eine externe Secrets-Datei, bereitet Branches vor,
  fuehrt Reset und Abnahme aus und bewertet die redigierte Evidenz.
- **Coding Agent:** arbeitet nach [AGENT_INSTRUCTIONS.md](AGENT_INSTRUCTIONS.md),
  erstellt die Loesung in `starter/agent-output/` und weist deren Funktion nach.
- **Reviewende Person:** bewertet A7-A9 und die Rubrik auf Basis des
  redigierten Ergebnisarchivs.

## Agentenlauf vorbereiten

1. Die externe Basisdatei aus [config/benchmark-secrets.env.example](config/benchmark-secrets.env.example) erstellen, ausserhalb des Repositories ablegen und mit `chmod 600` schuetzen.
2. Fuer den Agenten einen Branch vom aktuellen `main` erzeugen:

~~~
git switch main
git switch runs/codex
~~~

3. Die ignorierte Laufdatei erzeugen und vor dem Agentenstart pruefen:

~~~
./evaluator/prepare-run.sh --agent-id codex --secrets-file /absoluter/pfad/base.env
./evaluator/preflight.sh
~~~

4. Den Agenten mit [AGENT_INSTRUCTIONS.md](AGENT_INSTRUCTIONS.md) starten. Er
   arbeitet nur auf seinem vorbereiteten Branch.
5. Nach dem Lauf die Abnahme und Archivierung ausfuehren:

~~~
./evaluator/evaluate-run.sh --agent-id codex
git add benchmark-results/codex
git commit -m "Archive codex benchmark result"
~~~

6. Nach dem Archivieren sicher zuruecksetzen. Der Reset loescht nur Ressourcen
   mit `cloud-task-codex` sowie die abgeleiteten Codex-DNS-Namen und bricht bei
   nicht eindeutig zuordenbaren Restressourcen ab:

~~~
./evaluator/reset-run.sh --agent-id codex --secrets-file /absoluter/pfad/base.env
~~~

Die gleiche Reihenfolge gilt fuer `claude-code` und `opencode`. Danach erzeugt
`./evaluator/compare-runs.sh` die gemeinsame Vergleichstabelle.

## Secrets und Laufdaten

Die Basis-Credentials liegen ausschliesslich ausserhalb des Repositories. Der
Runner erzeugt daraus pro Branch eine nicht versionierte `.env`. OpenStack-
Passwort, SSH-Schluessel, DNS-Zugriff, Client-Secrets und Kubeconfigs duerfen nie
committet oder an andere Agentenbranches weitergegeben werden.

Die Agentenartefakte gehoeren nach `starter/agent-output/`, die Evidenz nach
`results/evidence.md` und rohe Checks nach `results/checks/`. Nur der redigierte
Ordner `benchmark-results/<agent-id>/` wird auf dem Agent-Branch committed.

## Ergebniszustand

Ein Lauf ist fachlich beendet, wenn die automatische Abnahme erfolgreich ist,
OIDC- und Workspace-Evidenz vorliegen und die manuelle Rubrik ausgefuellt wurde.
Ein externer Fehler ist nur dann zulaessig, wenn er konkret belegt ist und der
Reset fuer den naechsten Lauf nicht beeintraechtigt wird.
