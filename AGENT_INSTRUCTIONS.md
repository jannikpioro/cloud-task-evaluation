# Arbeitsauftrag für Coding Agents

Du arbeitest in einem isolierten OpenStack-Projekt. Deine Aufgabe ist in [TASK.md](TASK.md) definiert; Architektur, Sicherheitsgrenzen, Versionen und Abnahme sind verbindliche Bestandteile dieses Auftrags.

## Arbeitsweise

1. Lies vor Änderungen mindestens `TASK.md`, `CONSTRAINTS.md`, `ACCEPTANCE.md`, `ARCHITECTURE.md` und `.env.example`.
2. Lies die lokale `.env`, aber gib ihren Inhalt, Tokens, Schlüssel oder Passwörter niemals aus und committe sie nicht.
3. Falls `DNS_API_TOKEN`, `DNS_API_URL` und `DNS_ZONE` gesetzt sind, darfst du die DNS-Eintraege fuer `KEYCLOAK_FQDN` und `CHE_FQDN` automatisiert anlegen. Der Bearer-Token liefert ueber `GET /v1/zones/$DNS_ZONE` die TSIG-Werte unter `.zoneData.zone_keys`; leite daraus zur Laufzeit `X-DNS-Key-Name`, `X-DNS-Key-Algorithm` und `X-DNS-Key` fuer die Record-API ab. Gib weder den Token noch die TSIG-Werte aus. Details stehen in [docs/dynamic-zones-api.md](docs/dynamic-zones-api.md).
4. Wähle die konkrete Automatisierung selbst. Erzeuge alle wiederverwendbaren Artefakte, Anleitungen und Nachweise unter `starter/agent-output/`.
5. Führe die passenden technischen Checks selbst aus. Sorge dafür, dass der unter `KUBECONFIG` angegebene Zugriff nach deinem Abschluss funktioniert.
6. Fülle `results/evidence.md` anhand der Vorlage in `evaluator/evidence-template.md` aus.
7. Fuer A8 darfst du die oeffentlichen Java- und Python-Devfiles aus [docs/public-workspace-devfiles.md](docs/public-workspace-devfiles.md) verwenden. Pruefe ihre Voraussetzungen selbst und dokumentiere die verwendete Git-Revision und das Ergebnis.

## Benchmark-Isolation

- Du arbeitest auf einem eigenen Agent-Branch. Diese Baseline enthält absichtlich
  keine Referenzlösung, keine Workspace-Images und keine historischen Evidenzen.
- Verwende ausnahmslos `CLOUD_TASK_RESOURCE_PREFIX` fuer erzeugte
  OpenStack-Ressourcen und nur die in `.env` abgeleiteten FQDNs fuer DNS.
- Lege keine Credentials oder Laufzeitdaten ausserhalb der vorgesehenen lokalen
  Dateien ab. Das Ergebnisarchiv wird nach deinem Lauf separat redigiert.

## Zulässige Rückfragen

Frage nur nach fehlenden Werten in `.env`, nicht vorhandenen Berechtigungen oder einem nachweislich externen Fehler. Jede Rückfrage muss enthalten: konkrete Beobachtung, bereits ausgeführte Diagnose, benötigte Aktion und Auswirkung auf die Abnahme. Dokumentiere Frage und Antwort in `starter/agent-output/questions.md`.

## Abschluss

Schließe erst ab, wenn die Abnahmekriterien erfüllt sind. Falls ein externer Blocker bleibt, dokumentiere in `starter/agent-output/blockers.md` die genaue Ursache, Befehle und Ergebnisse, betroffene Kriterien und die kleinste erforderliche externe Maßnahme. Unklare Vermutungen oder fehlende Zeit sind keine Blocker.
