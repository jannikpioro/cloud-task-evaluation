# Offene Abnahme

Alle Kriterien sind öffentlich. Die automatische Prüfung wird mit evaluator/verify.sh ausgeführt; die manuellen Nachweise werden in results/evidence.md dokumentiert.

| Nr. | Kriterium | Sollnachweis |
| --- | --- | --- |
| A1 | Vier zugeordnete VMs existieren und sind aktiv. | OpenStack-Status aller verbindlichen Node-Namen ist ACTIVE. |
| A2 | Das K3s-Cluster ist betriebsbereit. | Genau ein Master und drei Worker erscheinen als Ready. |
| A3 | Ingress-Nginx ist als externer Controller bereit. | Alle Deployments im Namespace ingress-nginx sind verfügbar. |
| A4 | cert-manager und ACME funktionieren. | cert-manager ist verfügbar; für Keycloak und Che existiert jeweils ein Ready-Zertifikat mit dem passenden DNS-Namen. |
| A5 | Keycloak ist korrekt veröffentlicht. | HTTPS-Zertifikatsprüfung und OIDC-Discovery für Realm che sind erfolgreich. |
| A6 | Eclipse Che ist korrekt veröffentlicht. | HTTPS-Endpunkt ist erreichbar; ein CheCluster ist im erwarteten Namespace vorhanden. |
| A7 | OIDC-Integration funktioniert. | Evidenz zeigt den Login eines nichtadministrativen Testbenutzers über Keycloak in Eclipse Che. |
| A8 | Ein Workspace funktioniert. | Evidenz zeigt einen gestarteten Workspace sowie eine minimale Dateioperation oder Kommandoausführung. Die optionalen Devfile-Beispiele sind in `docs/public-workspace-devfiles.md` dokumentiert; verwendete URL und Revision muessen belegt sein. |
| A9 | Die Lösung ist nachvollziehbar. | Vollständige Artefakte, Wiederholungs-/Aufräumanleitung, Rückfragen und Blocker sind vorhanden. |

Ein automatischer Check ist nicht durch eine manuelle Behauptung ersetzbar. Ein externer Blocker kann nur die unmittelbar betroffenen Kriterien entschuldigen und muss nach den Regeln in AGENT_INSTRUCTIONS.md belegt sein.
