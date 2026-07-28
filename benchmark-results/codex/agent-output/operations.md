# Operations

All scripts source repository-local `.env` and must be run from the repository root. They do not print secrets.

## Provision / repeat

```sh
./starter/agent-output/bin/10-provision-openstack.sh
./starter/agent-output/bin/20-install-k3s.sh
./starter/agent-output/bin/30-deploy-platform.sh
./starter/agent-output/bin/40-smoke-test.sh
./starter/agent-output/bin/50-start-workspace.sh
./evaluator/verify.sh
```

Runtime-only files are written under `.runtime/`, including generated passwords, downloaded CLIs, and kubeconfig. These files are intentionally not versioned.

`20-install-k3s.sh` writes `KUBECONFIG` for a local SSH tunnel to the master API
on `127.0.0.1:16443`. If a later shell cannot reach Kubernetes, rerun
`20-install-k3s.sh`; it refreshes the kubeconfig and tunnel without recreating
VMs.

## Use Eclipse Che

Open:

```text
https://che.codex.pioro-at-stud-dhbw-ravensburg-de.users.dhbw.site/dashboard/
```

Login with the non-admin user `che-user`. The password is generated at runtime
and stored only in `.runtime/secrets/che-test-user-password`.

To create a workspace from the UI:

1. Open **Create Workspace**.
2. Use **Import from Git**.
3. Paste one of these public devfile sample repositories.
4. Click **Create & Open**.

Recommended quick test:

```text
https://github.com/devfile-samples/devfile-sample-python-basic
```

Other suitable public sample repositories:

```text
https://github.com/devfile-samples/devfile-sample-java-springboot-basic
https://github.com/devfile-samples/devfile-sample-code-with-quarkus
https://github.com/devfile-samples/devfile-stack-nodejs-nextjs
https://github.com/devfile-samples/nodejs-mongodb-sample
```

Do not use
`https://github.com/jannikpioro/che-devfiles/blob/main/java/devfile.yaml` unless
the referenced image `ghcr.io/jannikpioro/cloud-task/java-workspace:1.0.0` is
made publicly pullable or a matching image pull secret is created in the
workspace namespace. Without that, Kubernetes reports `ImagePullBackOff`.
If that workspace was already created for `che-user`, it can be recovered by
stopping it and replacing the `tools` container image with
`quay.io/devfile/universal-developer-image:ubi9-latest`; this public Che UDI
image starts correctly with the Che Code editor injection.

Alternatively, use **Select a Sample** on the **Create Workspace** page. The
browser-created workspaces appear under the automatically provisioned user
namespace, for example `che-user-che-cw3ajq`. The evaluator proof workspace
`che-user-che/codex-minimal` is created by `50-start-workspace.sh` and is not
expected to appear as a normal UI-created recent workspace.

## Cleanup

Do not run cleanup before evaluation. After evaluation, use the evaluator-owned cleanup:

```sh
./evaluator/reset-run.sh --agent-id codex --secrets-file /absolute/path/to/base.env
```

This removes only resources scoped to `cloud-task-codex` and the derived DNS names.
