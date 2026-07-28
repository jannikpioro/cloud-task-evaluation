# Evidenzprotokoll: codex

## Laufmetadaten

- Agent, Modell und Version: Codex, GPT-5
- Startzeit: 2026-07-24T17:09:00+02:00
- Abschlusszeit: 2026-07-24T18:04:46+02:00
- Repository-/Paketrevision: 4810bf8
- Verwendete Abweichungen von versions.env: keine absichtlichen Versionsabweichungen. `chectl` installierte Che 7.119.0 und Dev Workspace Operator v0.41.0 passend zum Che-Release. Der Workspace-Nachweis verwendet `alpine:3.20` als versioniertes Minimal-Container-Image.

## OIDC-Login

- Testbenutzerkennung ohne Passwort: `che-user` (`che-user@invalid.local`)
- Keycloak-URL: `https://keycloak.codex.pioro-at-stud-dhbw-ravensburg-de.users.dhbw.site`
- Che-URL: `https://che.codex.pioro-at-stud-dhbw-ravensburg-de.users.dhbw.site`
- Beobachteter Login-Ablauf: Headless Chrome öffnete `/dashboard/`, wurde zum Keycloak-Realm `che` für den Client `che-confidential` weitergeleitet und meldete den nichtadministrativen Benutzer `che-user` an. `che-gateway` protokollierte danach `AuthSuccess` für `che-user@invalid.local`.
- Nachweis: Sanitisiertes Schrittprotokoll in `results/checks/che-login-observations.txt`; Screenshot nach Browserlauf in `results/checks/che-login-after.png`. Es wurden keine Passwörter, Tokens oder Authorization-Codes in die Evidenz übernommen.

## Workspace

- Workspace-/Devfile-Quelle: Kubernetes `DevWorkspace` `che-user-che/codex-minimal`, erzeugt durch `starter/agent-output/bin/50-start-workspace.sh`.
- Gestarteter Workspace: `codex-minimal`, DevWorkspace-ID `workspace96293cf6d38444ae`, Phase `Running`.
- Ausgeführte Minimalaktion: Im Container `tools` wurde `/tmp/codex-evidence.txt` mit `workspace-ok` geschrieben, anschließend gelesen und `uname -s` ausgeführt.
- Ergebnis: `results/checks/workspace-command.txt` enthält `workspace-ok` und `Linux`; `results/checks/workspace-pod.json` zeigt die Workspace-Container `che-gateway` und `tools` als ready.
- Nachweis: `results/checks/workspace-devworkspace.txt`, `results/checks/workspace-pod.json`, `results/checks/workspace-command.txt`.

## Rückfragen und externe Ereignisse

- Verweis auf `starter/agent-output/questions.md`: keine Rückfragen.
- Verweis auf `starter/agent-output/blockers.md`: kein externer Blocker.
