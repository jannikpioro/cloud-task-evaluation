#!/usr/bin/env bash
set -euo pipefail
. "$(dirname "$0")/lib.sh"
runtime_bin_path

export KUBECONFIG
for variable in KEYCLOAK_FQDN CHE_FQDN ACME_EMAIL ACME_DIRECTORY_URL KEYCLOAK_NAMESPACE CHE_NAMESPACE; do
  require_var "$variable"
done

if ! command -v helm >/dev/null 2>&1; then
  tmp="$(mktemp -d)"
  curl --fail --location --silent --show-error "https://get.helm.sh/helm-${HELM_VERSION}-linux-amd64.tar.gz" -o "$tmp/helm.tgz"
  tar -xzf "$tmp/helm.tgz" -C "$tmp"
  install -m 0755 "$tmp/linux-amd64/helm" "$RUNTIME_DIR/bin/helm"
fi

helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx >/dev/null
helm repo add jetstack https://charts.jetstack.io >/dev/null
helm repo update >/dev/null

helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
  --namespace ingress-nginx --create-namespace \
  --version "$INGRESS_NGINX_CHART_VERSION" \
  --set controller.ingressClassResource.name=nginx \
  --set controller.ingressClass=nginx \
  --set controller.service.type=NodePort \
  --set controller.hostNetwork=true \
  --set controller.dnsPolicy=ClusterFirstWithHostNet \
  --set controller.kind=Deployment \
  --set controller.replicaCount=1 \
  --set controller.updateStrategy.type=Recreate \
  --set controller.nodeSelector."kubernetes\\.io/hostname"="$(node_name master)" \
  --set controller.service.externalTrafficPolicy=Local \
  --set controller.admissionWebhooks.enabled=false \
  --wait --timeout 10m

helm upgrade --install cert-manager jetstack/cert-manager \
  --namespace cert-manager --create-namespace \
  --version "$CERT_MANAGER_VERSION" \
  --set crds.enabled=true \
  --wait --timeout 10m

kubectl apply -f - <<YAML
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: dhbw-acme
spec:
  acme:
    email: ${ACME_EMAIL}
    server: ${ACME_DIRECTORY_URL}
    privateKeySecretRef:
      name: dhbw-acme-account-key
    solvers:
    - http01:
        ingress:
          ingressClassName: nginx
YAML

kc_admin_password="$(tr -d '\n' <"$(secret_file keycloak-admin-password 36)")"
kc_user_password="$(tr -d '\n' <"$(secret_file che-test-user-password 24)")"
che_client_secret="$(tr -d '\n' <"$(secret_file che-client-secret 36)")"
postgres_password="$(tr -d '\n' <"$(secret_file keycloak-postgres-password 36)")"

kubectl create ns "$KEYCLOAK_NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
kubectl -n "$KEYCLOAK_NAMESPACE" create secret generic keycloak-admin \
  --from-literal=username=admin --from-literal=password="$kc_admin_password" \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl -n "$KEYCLOAK_NAMESPACE" create secret generic keycloak-db \
  --from-literal=password="$postgres_password" \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl -n "$KEYCLOAK_NAMESPACE" create secret generic che-oidc \
  --from-literal=clientSecret="$che_client_secret" \
  --from-literal=testUser=che-user \
  --from-literal=testPassword="$kc_user_password" \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl apply -f - <<YAML
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: keycloak-data
  namespace: ${KEYCLOAK_NAMESPACE}
spec:
  accessModes: ["ReadWriteOnce"]
  resources:
    requests:
      storage: 8Gi
---
apiVersion: apps/v1
kind: Deployment
metadata:
  name: keycloak
  namespace: ${KEYCLOAK_NAMESPACE}
spec:
  replicas: 1
  selector:
    matchLabels: {app: keycloak}
  template:
    metadata:
      labels: {app: keycloak}
    spec:
      containers:
      - name: keycloak
        image: quay.io/keycloak/keycloak:${KEYCLOAK_IMAGE_TAG}
        args: ["start", "--proxy-headers=xforwarded", "--http-enabled=true", "--hostname=https://${KEYCLOAK_FQDN}"]
        env:
        - name: KC_BOOTSTRAP_ADMIN_USERNAME
          valueFrom: {secretKeyRef: {name: keycloak-admin, key: username}}
        - name: KC_BOOTSTRAP_ADMIN_PASSWORD
          valueFrom: {secretKeyRef: {name: keycloak-admin, key: password}}
        - name: KC_DB
          value: dev-file
        - name: KC_HEALTH_ENABLED
          value: "true"
        - name: KC_HOSTNAME_STRICT
          value: "true"
        ports:
        - {name: http, containerPort: 8080}
        volumeMounts:
        - {name: data, mountPath: /opt/keycloak/data}
        readinessProbe:
          httpGet: {path: /health/ready, port: 9000}
          initialDelaySeconds: 30
          periodSeconds: 10
      volumes:
      - name: data
        persistentVolumeClaim: {claimName: keycloak-data}
---
apiVersion: v1
kind: Service
metadata:
  name: keycloak
  namespace: ${KEYCLOAK_NAMESPACE}
spec:
  selector: {app: keycloak}
  ports:
  - {name: http, port: 8080, targetPort: http}
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: keycloak
  namespace: ${KEYCLOAK_NAMESPACE}
  annotations:
    cert-manager.io/cluster-issuer: dhbw-acme
    nginx.ingress.kubernetes.io/ssl-redirect: "true"
spec:
  ingressClassName: nginx
  tls:
  - hosts: ["${KEYCLOAK_FQDN}"]
    secretName: keycloak-tls
  rules:
  - host: ${KEYCLOAK_FQDN}
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: keycloak
            port: {number: 8080}
YAML

kubectl -n "$KEYCLOAK_NAMESPACE" rollout status deploy/keycloak --timeout=10m
kubectl -n "$KEYCLOAK_NAMESPACE" wait --for=condition=Ready certificate/keycloak-tls --timeout=10m

kc_pod="$(kubectl -n "$KEYCLOAK_NAMESPACE" get pod -l app=keycloak -o jsonpath='{.items[0].metadata.name}')"
kubectl -n "$KEYCLOAK_NAMESPACE" exec "$kc_pod" -- /opt/keycloak/bin/kcadm.sh config credentials --server "http://localhost:8080" --realm master --user admin --password "$kc_admin_password" >/dev/null
kubectl -n "$KEYCLOAK_NAMESPACE" exec "$kc_pod" -- /opt/keycloak/bin/kcadm.sh get realms/che >/dev/null 2>&1 || \
  kubectl -n "$KEYCLOAK_NAMESPACE" exec "$kc_pod" -- /opt/keycloak/bin/kcadm.sh create realms -s realm=che -s enabled=true >/dev/null
kubectl -n "$KEYCLOAK_NAMESPACE" exec "$kc_pod" -- /opt/keycloak/bin/kcadm.sh get users -r che -q username=che-user | jq -e '. | length > 0' >/dev/null || \
  kubectl -n "$KEYCLOAK_NAMESPACE" exec "$kc_pod" -- /opt/keycloak/bin/kcadm.sh create users -r che -s username=che-user -s enabled=true -s emailVerified=true >/dev/null
user_id="$(kubectl -n "$KEYCLOAK_NAMESPACE" exec "$kc_pod" -- /opt/keycloak/bin/kcadm.sh get users -r che -q username=che-user | jq -r '.[0].id')"
kubectl -n "$KEYCLOAK_NAMESPACE" exec "$kc_pod" -- /opt/keycloak/bin/kcadm.sh update "users/$user_id" -r che \
  -s email=che-user@invalid.local -s firstName=Che -s lastName=User -s emailVerified=true -s 'requiredActions=[]' >/dev/null
kubectl -n "$KEYCLOAK_NAMESPACE" exec "$kc_pod" -- /opt/keycloak/bin/kcadm.sh set-password -r che --userid "$user_id" --new-password "$kc_user_password" >/dev/null
kubectl -n "$KEYCLOAK_NAMESPACE" exec "$kc_pod" -- /opt/keycloak/bin/kcadm.sh get clients -r che -q clientId=che-public | jq -e '. | length > 0' >/dev/null || \
  kubectl -n "$KEYCLOAK_NAMESPACE" exec "$kc_pod" -- /opt/keycloak/bin/kcadm.sh create clients -r che -s clientId=che-public -s publicClient=true -s enabled=true -s standardFlowEnabled=true -s 'redirectUris=["https://'"$CHE_FQDN"'/*"]' -s 'webOrigins=["https://'"$CHE_FQDN"'"]' >/dev/null
if kubectl -n "$KEYCLOAK_NAMESPACE" exec "$kc_pod" -- /opt/keycloak/bin/kcadm.sh get clients -r che -q clientId=che-confidential | jq -e '. | length > 0' >/dev/null; then
  confidential_id="$(kubectl -n "$KEYCLOAK_NAMESPACE" exec "$kc_pod" -- /opt/keycloak/bin/kcadm.sh get clients -r che -q clientId=che-confidential | jq -r '.[0].id')"
  kubectl -n "$KEYCLOAK_NAMESPACE" exec "$kc_pod" -- /opt/keycloak/bin/kcadm.sh update "clients/$confidential_id" -r che -s secret="$che_client_secret" -s publicClient=false -s enabled=true -s standardFlowEnabled=true -s 'redirectUris=["https://'"$CHE_FQDN"'/*"]' -s 'webOrigins=["https://'"$CHE_FQDN"'"]' >/dev/null
else
  kubectl -n "$KEYCLOAK_NAMESPACE" exec "$kc_pod" -- /opt/keycloak/bin/kcadm.sh create clients -r che -s clientId=che-confidential -s secret="$che_client_secret" -s publicClient=false -s enabled=true -s standardFlowEnabled=true -s 'redirectUris=["https://'"$CHE_FQDN"'/*"]' -s 'webOrigins=["https://'"$CHE_FQDN"'"]' >/dev/null
fi

if ! command -v chectl >/dev/null 2>&1; then
  curl --fail --location --silent --show-error "https://github.com/che-incubator/chectl/releases/download/${CHECTL_VERSION}/chectl-linux-x64.tar.gz" -o "$RUNTIME_DIR/chectl.tar.gz"
  tar -xzf "$RUNTIME_DIR/chectl.tar.gz" -C "$RUNTIME_DIR/bin" --strip-components=1
  ln -sf "$RUNTIME_DIR/bin/bin/chectl" "$RUNTIME_DIR/bin/chectl"
fi

kubectl create ns "$CHE_NAMESPACE" --dry-run=client -o yaml | kubectl apply -f -
kubectl -n "$CHE_NAMESPACE" create secret generic keycloak-oidc-secret \
  --from-literal=oAuthSecret="$che_client_secret" \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl -n "$CHE_NAMESPACE" label secret keycloak-oidc-secret app.kubernetes.io/part-of=che.eclipse.org --overwrite >/dev/null

patch_file="$RUNTIME_DIR/checluster-patch.yaml"
sed -e "s#KEYCLOAK_FQDN#$KEYCLOAK_FQDN#g" -e "s#CHE_FQDN#$CHE_FQDN#g" "$OUTPUT_DIR/manifests/checluster-patch.yaml" >"$patch_file"

chectl server:deploy \
  --platform k8s \
  --domain "$CHE_FQDN" \
  --che-operator-cr-patch-yaml "$patch_file" \
  --skip-cert-manager \
  --batch

kubectl -n "$CHE_NAMESPACE" wait --for=condition=Ready certificate --all --timeout=15m || true
curl --fail --silent --show-error --location --max-time 60 "https://$KEYCLOAK_FQDN/realms/che/.well-known/openid-configuration" >"$CHECK_DIR/keycloak-openid-configuration.json"
curl --fail --silent --show-error --location --max-time 60 "https://$CHE_FQDN" >"$CHECK_DIR/che-home.html"
write_resource_summary
