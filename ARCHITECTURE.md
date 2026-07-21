# Zielarchitektur

## Cloud und Netzwerk

Die vier Ubuntu-24.04-VMs liegen im Projekt-Netzwerk `OS_NETWORK_NAME`. Der Master besitzt eine Floating IP aus `OS_EXTERNAL_NETWORK_NAME` für SSH und den externen Ingress. Worker benötigen nur dann eine Floating IP, wenn die gewählte Umsetzung sie technisch benötigt. Security Groups erlauben mindestens SSH für die Laufverwaltung sowie HTTP und HTTPS für ACME und die beiden Anwendungen.

## Kubernetes

Der Master betreibt die K3s-Control-Plane. Alle drei Worker sind dem Cluster beigetreten und stehen auf `Ready`. Deaktiviere den vorinstallierten K3s-Traefik nur, wenn Ingress-Nginx tatsächlich die Rolle des Ingress-Controllers übernimmt. Die Kubernetes-API bleibt auf private oder administrativ abgesicherte Zugriffe beschränkt.

## Plattformdienste

- Ingress-Nginx besitzt die IngressClass `nginx` und ist extern erreichbar.
- cert-manager verwendet einen ClusterIssuer für `ACME_DIRECTORY_URL` und HTTP-01 über die IngressClass `nginx`.
- Keycloak läuft im Namespace `KEYCLOAK_NAMESPACE`, hat persistente Datenhaltung und ist über `KEYCLOAK_FQDN` mit einem gültigen Zertifikat erreichbar.
- Eclipse Che läuft im Namespace `CHE_NAMESPACE`, ist über `CHE_FQDN` erreichbar und verwendet Keycloak als OIDC-Provider.

## OIDC

Der Keycloak-Realm für Che enthält mindestens einen Benutzer für den Funktionsnachweis, einen öffentlichen Browser-Client und den für Che erforderlichen vertraulichen Client. Redirect-URIs sind auf die konkrete HTTPS-Che-URL begrenzt. Client- und Admin-Secrets liegen in Kubernetes-Secrets oder der lokalen Laufumgebung, nicht im Repository.
