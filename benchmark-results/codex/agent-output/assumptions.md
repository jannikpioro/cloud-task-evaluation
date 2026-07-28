# Assumptions

- Administrative Kubernetes access is maintained through an SSH tunnel to the master API on `127.0.0.1:16443`; the Kubernetes API is not opened broadly to the internet.
- The non-admin functional user is `che-user`. Runtime-only generated passwords and client secrets remain in `.runtime/secrets/` and Kubernetes Secrets, not in repository artifacts.
- DNS automation manages only the two `.env` FQDNs for Keycloak and Che under the configured zone.
