# DHBW Dynamic Zones API

Diese Referenz ist eine Markdown-Fassung der bereitgestellten Dokumentation
`Self-service Portal.pdf`, ergänzt um die mitgelieferte `swagger.json`.
Sie beschreibt ausschliesslich den fuer diese Aufgabe benoetigten DNS-Ablauf.

## Authentifizierung und Schluessel

`DNS_API_TOKEN` ist ein Bearer-Token fuer das Self-service-Portal. Er ist
kein unmittelbarer Ersatz fuer die TSIG-Daten der DNS-Record-Endpunkte.
Die Record-API erwartet bei Lesen, Anlegen und Loeschen diese HTTP-Header:

```text
X-DNS-Key-Name: <keyname>
X-DNS-Key-Algorithm: <algorithm>
X-DNS-Key: <key>
```

Es werden keine separaten TSIG-Secrets bereitgestellt. Der Agent leitet sie
zur Laufzeit aus der ihm zugewiesenen Zone ab und darf sie weder ausgeben noch
in Artefakten, Logs oder Git ablegen.

1. Die Zone mit Bearer-Authentifizierung abrufen:

```text
GET $DNS_API_URL/v1/zones/$DNS_ZONE
Authorization: Bearer $DNS_API_TOKEN
```

2. Die aktuelle Serverantwort hat einen aeusseren Container und liefert die
   Schluessel unter `.zoneData.zone_keys`. Der erste Eintrag enthaelt
   `keyname`, `algorithm` und `key`.

```json
{
  "zoneData": {
    "zone": "example.dhbw.site",
    "zone_keys": [
      {"keyname": "...", "algorithm": "...", "key": "..."}
    ]
  }
}
```

3. Diese drei Werte nur im Arbeitsspeicher bzw. in lokalen, ignorierten
   Laufdateien verwenden und als TSIG-Header an die Record-Aufrufe uebergeben.

Die Swagger-Spezifikation beschreibt die Zonenantwort teilweise ohne den
`zoneData`-Container. Automatisierung soll deshalb bevorzugt
`.zoneData.zone_keys` lesen und fuer abweichende API-Versionen allenfalls auf
`.zone_keys` zurueckfallen.

## DNS-Records

Die verwendeten Endpunkte sind:

```text
GET  $DNS_API_URL/v1/dns/records?zone=$DNS_ZONE
POST $DNS_API_URL/v1/dns/records/create
POST $DNS_API_URL/v1/dns/records/delete
```

Die beiden POST-Endpunkte erwarten einen JSON-Body mit mindestens den in der
Swagger-Datei definierten Record-Feldern `name`, `type`, `value`, `ttl` und
`zone`. Die Definition enthaelt ebenfalls `key`, `key_name` und
`key_algorithm`. Fuer Kompatibilitaet mit dem beobachteten Dienst sollen die
TSIG-Werte sowohl in den Headern als auch in diesen drei Body-Feldern gesetzt
werden, falls die API sie akzeptiert.

Die automatisierten Namen sind ausschliesslich die aus der `.env` abgeleiteten
FQDNs `KEYCLOAK_FQDN` und `CHE_FQDN`. Andere Zonen oder Records duerfen nicht
veraendert werden.

## Sicherheitsregeln

- Bearer-Token, TSIG-Key und SSH-/OpenStack-Credentials sind Secrets.
- Keine Shell-Debug-Ausgabe mit `set -x` fuer Requests mit Secrets verwenden.
- Fehlerantworten dokumentieren, ohne Header oder Request-Body mit Schluesseln
  zu speichern.
- Vor dem Anlegen und Loeschen Name und Zone auf die fuer den Lauf erlaubten
  FQDNs begrenzen.
