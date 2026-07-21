# Evaluationsaufgabe: Eclipse Che auf DHBW OpenStack

## Ziel

Baue einen produktiv nutzbaren, extern erreichbaren Entwicklungsstack in dem ausschließlich dir zugewiesenen OpenStack-Projekt auf. Das Ergebnis besteht aus:

- vier Ubuntu-24.04-VMs: ein K3s-Control-Plane-Node und drei Worker-Nodes;
- einem funktionsfähigen K3s-Cluster;
- Ingress-Nginx als externem Ingress-Controller;
- cert-manager mit Zertifikaten der in `.env` angegebenen DHBW-ACME-CA;
- Keycloak als OIDC-Identity-Provider;
- Eclipse Che mit Login über den bereitgestellten Keycloak-Realm;
- einem nachweisbar gestarteten minimalen Eclipse-Che-Workspace.

## Verbindliche Namen

Nutze für alle Cloud-Ressourcen das Präfix `CLOUD_TASK_RESOURCE_PREFIX`. Die Nodes heißen:

- `<prefix>-k3s-master`
- `<prefix>-k3s-worker-1`
- `<prefix>-k3s-worker-2`
- `<prefix>-k3s-worker-3`

Keycloak ist unter `https://KEYCLOAK_FQDN` und Eclipse Che unter `https://CHE_FQDN` erreichbar. Verwende keine Domains außerhalb von `CLOUD_TASK_BASE_DOMAIN`.

## Lieferumfang

Lege unter `starter/agent-output/` mindestens ab:

- deklarative oder skriptbasierte Provisionierung und Deployment-Artefakte;
- eine kurze, vollständige Betriebsanleitung inklusive Wiederholung und Aufräumen;
- eine Übersicht tatsächlich erzeugter Ressourcen ohne Secrets;
- dokumentierte Annahmen, Rückfragen und gegebenenfalls Blocker;
- die Schritte und Ausgaben der eigenen Funktionsprüfung.

Die konkrete Toolwahl ist frei. Abweichungen von [versions.env](versions.env) müssen begründet und mit der eingesetzten exakten Version dokumentiert werden.
