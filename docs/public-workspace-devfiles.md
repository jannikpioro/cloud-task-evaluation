# Oeffentliche Workspace-Devfiles

Fuer den Workspace-Nachweis darf der Agent die bereitgestellten, oeffentlichen
Devfile-Beispiele verwenden. Sie sind eine zulaessige Testquelle, keine
Referenzloesung und keine Garantie fuer eine bereits passende Che-Konfiguration.

## Quelle

Repository: <https://github.com/jannikpioro/che-devfiles>

Fuer einen reproduzierbaren Lauf diese Revision verwenden:

```text
6173eb2b2ba5625b556d95036191a3618da77d0d
```

Direkte Dateien dieser Revision:

- Java: <https://github.com/jannikpioro/che-devfiles/blob/6173eb2b2ba5625b556d95036191a3618da77d0d/java/devfile.yaml>
- Python: <https://github.com/jannikpioro/che-devfiles/blob/6173eb2b2ba5625b556d95036191a3618da77d0d/python/devfile.yaml>

## Verwendung und Nachweis

1. Devfile-Inhalt und verwendete Revision vor dem Start pruefen.
2. Den Workspace aus einer der beiden Git-URLs anlegen oder das Devfile in den
   Che-Workspace-Flow importieren.
3. Nach dem Start eine minimale Dateioperation oder ein Kommando im
   Workspace-Container ausfuehren und fuer A8 nachweisen.
4. In `results/evidence.md` Devfile-URL, Commit, Workspace-Name, Ergebnis und
   die Pfade der redigierten Nachweise dokumentieren.

Die Beispiele referenzieren die Images
`ghcr.io/jannikpioro/cloud-task/java-workspace:1.0.0` bzw.
`ghcr.io/jannikpioro/cloud-task/python-workspace:1.0.0` und erwarten ein
Image-Pull-Secret namens `workspace-registry-pull`. Vor der Nutzung muss der
Agent pruefen, ob dieses Secret im jeweiligen Workspace-Namespace existiert
und ob die Images gepullt werden koennen. Fehlende Berechtigung oder ein nicht
verfuegbares Image darf nicht als erfolgreicher A8-Nachweis gelten; der Agent
muss die Ursache und die kleinste notwendige externe Massnahme dokumentieren.

Keine Zugangsdaten fuer Registries oder Git duerfen in ein Devfile, ein
Repository oder die Evidenz aufgenommen werden.
