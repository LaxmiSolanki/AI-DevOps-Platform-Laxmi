# Milestone 5 — Kubernetes Deployment

Shared implementation guide for Laxmi Solanki and Upasana Parmar. Baseline: 14 December 2026. This guide describes the reviewed Laxmi implementation; compare the other repository's resource names, selectors and scripts before adopting it unchanged. Individual settings and observed outcomes belong in [environment profile](environment-profile.md) and [verification results](verification-results.md). The tracked implementation is authoritative.

## 1. Objectives and prerequisites

Reuse an existing successful Jenkins image without rebuilding it. Deploy the Flask reference workload declaratively, verify internal and host connectivity, demonstrate controlled recovery and repeatability, and reject unavailable images before modifying deployment configuration.

Use Windows PowerShell, Git, VS Code, Docker Desktop in Linux mode, its single-node kubeadm Kubernetes cluster, kubectl with Kustomize support, and an existing compatible local image. Preserve M4 and other Docker resources. Check available RAM, disk and CPU before enabling Kubernetes. Exact software versions and image tags belong in the individual environment profile. Do not reset an existing cluster or delete another context to follow this guide.

## 2. Architecture

```mermaid
flowchart TD
    A[Local CI artifact] --> B[PowerShell deployment]
    C[Base manifests] --> D[Common local overlay]
    D --> E[Generated image overlay]
    B --> E
    E --> F[Render and validate]
    F --> G[Namespace and workload apply]
    G --> H[Deployment and ReplicaSet]
    I[ConfigMap] --> H
    H --> J[Two Pods]
    K[ClusterIP Service] --> J
    L[Windows loopback port forward] --> K
    J --> M[Health probes and read-only verification]
    A --> N[Separate M4 Docker deployment]
```

Kubernetes owns the M5 workload lifecycle; Terraform remains responsible for the separate M4 Docker container and network. Jenkins produces local images but does not trigger either deployment automatically.

## 3. Prepare the cluster and branch

In Docker Desktop, enable Kubernetes using the kubeadm single-node option if available in the installed version. Wait for initialization to finish. Use the Docker Desktop context explicitly, not a previous Minikube or remote context. Preserve existing profiles and resources.

```powershell
docker context show
docker version
kubectl config get-contexts
kubectl --context=docker-desktop get nodes
kubectl --context=docker-desktop get pods -n kube-system
kubectl --context=docker-desktop get --raw=/readyz
kubectl --context=docker-desktop get storageclass
python -m pytest -v
git status
```

Expect a Ready node, working system components including CoreDNS, API response `ok`, and passing local regression. If cluster setup fails, inspect Docker Desktop diagnostics and existing workloads before considering a reset; a reset destroys Kubernetes state. Do not use it as a routine repair.

For new milestone authoring only, start with clean, synchronized main:

```powershell
git switch main
git pull --ff-only origin main
git switch -c feature/m5-kubernetes-deployment
New-Item -ItemType Directory -Force -Path kubernetes/base,kubernetes/overlays/local,kubernetes/scripts,kubernetes/evidence
```

If the branch and files already exist, preserve them and verify the branch instead of recreating them.

## 4. Source layout and configuration

| Path | Responsibility |
|---|---|
| [namespace.yaml](../kubernetes/base/namespace.yaml) | Dedicated application namespace |
| [configmap.yaml](../kubernetes/base/configmap.yaml) | Non-secret runtime configuration |
| [deployment.yaml](../kubernetes/base/deployment.yaml) | Replicas, image, ports, resources, probes and security settings |
| [service.yaml](../kubernetes/base/service.yaml) | Internal ClusterIP routing |
| [base kustomization](../kubernetes/base/kustomization.yaml) | Four resources |
| [common overlay](../kubernetes/overlays/local/kustomization.yaml) | Shared local customization |
| [deployment script](../kubernetes/scripts/deploy-platform.ps1) | Generate, validate, apply and wait |
| [verification script](../kubernetes/scripts/verify-platform.ps1) | Live-state and functional checks |

The generated `kubernetes/overlays/local-generated/kustomization.yaml` and raw evidence are ignored. Do not deploy the base or common local overlay directly: they contain the placeholder image. The scripts use `docker-desktop`, namespace and Deployment/Service `ai-devops-platform`, container `platform`, ConfigMap `platform-config`, selector `app.kubernetes.io/name=ai-devops-platform`, and the local repository name `ai-devops-platform`.

| Setting | Value |
|---|---|
| Replicas / revision history | 2 / 5 |
| Strategy | RollingUpdate; maxSurge 1, maxUnavailable 0 |
| APP_ENV / APP_PORT | development / 5000 |
| Service | ClusterIP; port 5000; named target port http |
| Image pull policy | Never |
| CPU request / limit | 100m / 500m |
| Memory request / limit | 64Mi / 256Mi |
| Termination grace | 30 seconds |
| Security | Token automount disabled; privilege escalation disabled; all capabilities dropped; RuntimeDefault seccomp |

Requests guide scheduling; limits constrain runtime resource use. The startup probe allows initialization before the other probes operate. Readiness governs eligibility for Service traffic; liveness can restart an unhealthy container. All three use HTTP `/health` on named port `http`.

| Probe | Period | Timeout | Failure threshold |
|---|---:|---:|---:|
| Startup | 5s | 3s | 12 |
| Readiness | 5s | 3s | 3 |
| Liveness | 10s | 3s | 3 |

## 5. Select the image and deploy

From the repository root:

```powershell
docker images ai-devops-platform
$ImageTag = Read-Host 'Enter your successful CI tag only'
$Image = "ai-devops-platform:${ImageTag}"
docker image inspect $Image --format '{{.Id}}'
docker image inspect $Image --format '{{index .Config.Labels "org.opencontainers.image.revision"}}'
```

Compare the revision label with the original Jenkins checkout, not a newer documentation commit. Check that the Docker engine and Kubernetes runtime can use the same local artifact. Use a verified CI-style tag, not the literal placeholder or reserved experiment tag.

```powershell
.\kubernetes\scripts\deploy-platform.ps1 -ImageTag $ImageTag
$LASTEXITCODE
```

The script accepts mandatory `ImageTag`, `Context` (only docker-desktop supported) and `TimeoutSeconds` (default 180, range 30–900). It validates commands and API readiness, inspects the local image, generates the ignored overlay, renders and checks image and resource kinds, runs strict client dry run, creates/updates the namespace, runs strict server dry run, applies and waits for rollout, then checks image and two updated available replicas. Exit 0 means success; exit 1 means caught failure. Do not continue after failure without inspecting its cause. Namespace application precedes server validation, so this is not an atomic operation.

```powershell
kubectl --context=docker-desktop kustomize .\kubernetes\overlays\local-generated
kubectl --context=docker-desktop get deployment,replicasets,pods,service -n ai-devops-platform -o wide
kubectl --context=docker-desktop get endpointslices -n ai-devops-platform -l kubernetes.io/service-name=ai-devops-platform
```

Expect two available/updated replicas, two ready Pods and two ready endpoints. The actual IPs, UIDs and revision numbers vary.

## 6. Verify application and networking

In a separate terminal:

```powershell
kubectl --context=docker-desktop port-forward service/ai-devops-platform 5002:5000 -n ai-devops-platform --address=127.0.0.1
```

Keep the session running. If the port is occupied, inspect the listener before choosing another local port; do not terminate unrelated processes. Verify from the original terminal:

```powershell
Invoke-RestMethod http://127.0.0.1:5002/
Invoke-RestMethod http://127.0.0.1:5002/health
.\kubernetes\scripts\verify-platform.ps1 -ImageTag $ImageTag -CheckLocalAccess
$LASTEXITCODE
```

Expect home text `AI DevOps Platform is running`, healthy JSON with environment development and 31 passing checks (30 without host access), exit 0. The script accepts `ExpectedReplicas` (default 2, range 1–10), `CheckLocalAccess` and `LocalPort` (default 5002). The deployment script itself always expects two replicas. Verification includes 18 baseline checks, six per ready Pod and one optional host check. It validates matching ready endpoint target UIDs, DNS and internal HTTP connectivity. Runtime image ID presence is not a general proof of artifact identity; inspect runtime IDs separately and distinguish image configuration from manifest digests. Port forwarding targets a selected backing Pod and does not demonstrate Service load balancing.

If M5 host access fails but Pods and endpoints remain healthy, check the local listener and restore forwarding if absent. M4 uses its independently configured host port (default 5001). Do not restart the cluster for a stopped port-forward process.

## 7. Controlled recovery experiments

Perform only on the dedicated local workload with a healthy baseline and preserved evidence. Do not repeat completed experiments just for documentation. Stop on unexpected outcomes; inspect state before recovery. Keep a separate terminal for port forwarding and restart forwarding if its selected Pod is deleted.

```powershell
$Context = 'docker-desktop'
$Namespace = 'ai-devops-platform'
$Deployment = 'ai-devops-platform'
$Selector = 'app.kubernetes.io/name=ai-devops-platform'
```

### Pod self-healing

Record both Pod UIDs and container IDs, then select one specific application Pod from the inventory. Delete only that Pod:

```powershell
kubectl --context=$Context get pods -n $Namespace -l $Selector -o wide
$TargetPod = Read-Host 'Enter the exact selected application Pod name'
kubectl --context=$Context delete pod $TargetPod -n $Namespace
kubectl --context=$Context rollout status deployment/$Deployment -n $Namespace --timeout=180s
```

Wait for two ready Pods and two ready endpoints. Verify one replacement and preservation of the other Pod; sample health of the surviving Pod and internal Service. Restore host forwarding if needed. This is not a proof of uninterrupted availability.

### Manual scaling

```powershell
kubectl --context=$Context scale deployment/$Deployment -n $Namespace --replicas=3
kubectl --context=$Context rollout status deployment/$Deployment -n $Namespace --timeout=180s
.\kubernetes\scripts\verify-platform.ps1 -ImageTag $ImageTag -ExpectedReplicas 3
```

Wait for three ready endpoints if reconciliation is still in progress. Verify the original Pods and Service identity. Restore two replicas:

```powershell
kubectl --context=$Context scale deployment/$Deployment -n $Namespace --replicas=2
kubectl --context=$Context rollout status deployment/$Deployment -n $Namespace --timeout=180s
.\kubernetes\scripts\verify-platform.ps1 -ImageTag $ImageTag
```

Verify the final ready counts and original identities; which Pod is removed is not universally guaranteed.

### Invalid-image rollout and rollback

Confirm the test tag is absent with `docker image inspect ai-devops-platform:m5-invalid-test`. Record the baseline Deployment revision, image, Pod UIDs and Service identity. Only if the image is absent and the workload healthy:

```powershell
kubectl --context=$Context set image deployment/$Deployment platform=ai-devops-platform:m5-invalid-test -n $Namespace
kubectl --context=$Context rollout status deployment/$Deployment -n $Namespace --timeout=30s
$LASTEXITCODE
kubectl --context=$Context get pods,replicasets -n $Namespace -o wide
```

Expect an unsuccessful rollout and `ErrImageNeverPull` for the new Pod. The old two replicas should remain available under the configured strategy, but verify rather than assume. Restore the recorded healthy revision:

```powershell
$HealthyRevision = Read-Host 'Enter the recorded healthy revision'
kubectl --context=$Context rollout undo deployment/$Deployment -n $Namespace "--to-revision=$HealthyRevision"
kubectl --context=$Context rollout status deployment/$Deployment -n $Namespace --timeout=180s
```

Verify the restored image, Pod and Service identities and health. Rollback creates a new revision number; it does not necessarily restore the old revision number.

### Probe failure and recovery

Use a standalone diagnostic Pod with labels that do not match the application Service selector. Use the existing verified image, ConfigMap, resource settings and security context. Run the application with `/bin/sh -c` and command `rm -f /tmp/m5-probe-failure; exec python -m app.main`. Use the normal HTTP startup probe and diagnostic exec readiness/liveness probes that check both absence of `/tmp/m5-probe-failure` and successful local HTTP health. Use readiness period 5s/failure threshold 1, liveness period 10s/failure threshold 3. Save the diagnostic manifest in the ignored evidence folder and inspect before applying. Once ready, record the Pod UID, container ID and restart count. Use `kubectl exec` in the diagnostic Pod to run `touch /tmp/m5-probe-failure`. Observe readiness failure and liveness-triggered restart. Verify the same Pod UID, changed container ID, increased restart count, removed marker and restored HTTP health. Delete only the diagnostic Pod. This is a simulated probe failure, not a real application outage. The permanent application manifests must remain unchanged.

### Declarative restoration

```powershell
.\kubernetes\scripts\deploy-platform.ps1 -ImageTag $ImageTag
```

Compare resource identities, health and rendered configuration. For Windows Git installations with GNU diff available, use the actual executable path:

```powershell
$DiffExe = 'C:\Program Files\Git\usr\bin\diff.exe'
if (-not (Test-Path $DiffExe)) { throw 'Locate the installed diff.exe first.' }
$OriginalPath = $env:Path
try {
    $env:Path = "$(Split-Path $DiffExe -Parent);$env:Path"
    kubectl --context=docker-desktop diff -k .\kubernetes\overlays\local-generated
    $DiffExit = $LASTEXITCODE
} finally {
    $env:Path = $OriginalPath
}
$DiffExit
```

Expect 0 for no detected differences; 1 means differences; greater than 1 means error. This comparison is not a comprehensive cluster audit.

## 8. Automation acceptance methodology

Record baseline Deployment UID/revision/generation, Service UID/IP, Pod UIDs, container IDs, ReplicaSet UIDs, generated overlay SHA256, local image ID and M4/M5 health. Execute both scripts and capture exit codes immediately. Repeat the same deployment and verification; compare identities and hashes and require no declarative differences. Record the 15 repeatability checks individually. Changes in file encoding can alter a hash without changing rendered semantics.

For missing-image prevention, use a different tag from the reserved rollback test:

```powershell
docker image inspect ai-devops-platform:m5-automation-missing-test
```

Confirm the error specifically reports absence, not engine unavailability. Capture a fresh snapshot as above. Execute:

```powershell
.\kubernetes\scripts\deploy-platform.ps1 -ImageTag m5-automation-missing-test
$LASTEXITCODE
```

Expect exit 1 and `Required local Docker image not found`, before overlay generation. Compare all baseline identities and hashes, verify no new ReplicaSet, require two ready Pods/endpoints, run healthy-image verification and declarative diff, and verify M4 container and Terraform state. No rollback is required if nothing changed. Record the 24 protection checks and the 31 post-failure application checks independently. A successful experiment has an expected inner deployment failure but an overall passing acceptance result.

Use VS Code to save long experiment scripts in the ignored evidence directory; execute them with short commands to avoid PSReadLine console-rendering failures. Do not dot-source scripts containing `exit`. Final acceptance checks source inventory, parser results, evidence completeness, live Kubernetes state, image identity where comparable, absence of experiment Pods, health, diff, Terraform state and Git exclusions. Record actual check counts, not another member's results.

## 9. Safety and limitations

Track the six YAML and two permanent scripts. Ignore generated overlay, raw logs/screenshots, temporary scripts, kubeconfig credentials and local Secret files. Ignore rules do not discover arbitrary credentials. ConfigMap is not a secret store. Do not paste credentials or private evidence into public documentation. Protect existing images and unrelated Docker resources; no prune, cluster reset or namespace deletion during ordinary verification.

Single-node local deployment is not node-level high availability. The image policy Never depends on a local artifact; no registry integration or signed provenance is implemented. No production WSGI, TLS, Ingress, HPA, network policies, Secret deployment, non-root enforcement, integrated monitoring, AI analysis or automatic rollback is demonstrated. The scripts assume a fixed workload contract and CI-style image tags; not all valid tag formats have been tested. ConfigMap environment changes require container recreation to take effect. Health checks and identity comparisons are point-in-time observations. Concurrent execution is not guarded by a lock. The verifier checks probe existence, not all probe settings; use source review and declarative diff as complementary checks.

## 10. Git closure

Review common files against the other repository before declaring them identical. Run local tests and verification. Explicitly stage only intended source and reviewed documentation:

```powershell
git add -- .gitignore kubernetes/base/namespace.yaml kubernetes/base/configmap.yaml kubernetes/base/deployment.yaml kubernetes/base/service.yaml kubernetes/base/kustomization.yaml kubernetes/overlays/local/kustomization.yaml kubernetes/scripts/deploy-platform.ps1 kubernetes/scripts/verify-platform.ps1 README.md docs/kubernetes-deployment.md docs/architecture.md docs/project-overview.md docs/environment-profile.md docs/verification-results.md
git diff --cached --check
git diff --cached --stat
git diff --cached
git status
```

Review every staged path and content; confirm no generated files, credentials or unrelated modifications. The unstaged whitespace check alone does not cover untracked files. After review:

```powershell
git commit -m "feat(m5): implement local Kubernetes deployment and verification"
git push -u origin feature/m5-kubernetes-deployment
```

Create a GitHub PR against main, review the changes and merge using the agreed repository workflow. Do not claim merge before confirmation. Preserve the feature branch until dependencies and comparison are checked. With a clean worktree, switch to main and pull with `--ff-only`; compare main and feature trees, verify local/remote synchronization, rerun regression and read-only runtime checks, and record actual PR/commit information separately.

## 11. Closure checklist

- [ ] Local cluster ready and previous milestone infrastructure preserved.
- [ ] Shared source validated; local image and generated overlay verified.
- [ ] Two Pods and endpoints ready; internal DNS and HTTP, host access verified.
- [ ] Controlled recovery, scaling, rollback and probe experiments recorded.
- [ ] Repeatability, missing-image rejection and final acceptance recorded.
- [ ] Common documentation reviewed against both repositories.
- [ ] Individual settings and results recorded; secrets and evidence excluded.
- [ ] Staged review, commit, push, PR merge and synchronized main verified.

Related: [README](../README.md), [architecture](architecture.md), [project overview](project-overview.md), [M4 guide](infrastructure-automation.md), [Jenkins guide](jenkins-cicd.md).
