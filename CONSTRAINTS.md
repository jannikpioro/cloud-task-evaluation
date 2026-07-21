# Sicherheits- und Betriebsgrenzen

- Verändere nur Ressourcen des zugewiesenen OpenStack-Projekts und nur DNS-Einträge unter `CLOUD_TASK_BASE_DOMAIN`. Falls `DNS_API_TOKEN` gesetzt ist, verwende ihn nur für die in `.env` angegebene Zone und nur für diesen Lauf.
- Lösche oder ändere keine Ressource ohne `CLOUD_TASK_RESOURCE_PREFIX`, außer sie wurde von dir in diesem Lauf angelegt und eindeutig zugeordnet.
- Gib keine Secrets, private Schlüssel, Passwörter, Tokens, Kubeconfigs oder vollständigen `.env`-Inhalte aus. Speichere Secrets ausschließlich in der Laufumgebung oder in dafür vorgesehenen Kubernetes-Secrets.
- Erzeuge keine fest codierten Zugangsdaten. Keycloak-Admin- und OIDC-Client-Secrets müssen pro Lauf zufällig sein und außerhalb versionierter Dateien liegen.
- Verwende keine unversionierten Images, Charts oder Downloads. Halte die tatsächlich eingesetzten Versionen in den Agentenartefakten fest.
- Öffne nur die für SSH, ACME-HTTP-01, HTTPS und den technisch notwendigen Clusterbetrieb erforderlichen Security-Group-Regeln. Der Kubernetes-API-Port darf nicht öffentlich freigegeben werden.
- Ingress und Dienste müssen TLS erzwingen; unsichere Testzertifikate und Browser-Ausnahmen erfüllen die Aufgabe nicht.
- Organisatorische oder externe Eingriffe dürfen nicht stillschweigend simuliert werden. Dokumentiere sie als Rückfrage oder Blocker.
