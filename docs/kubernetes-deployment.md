# AI DevOps Platform — Kubernetes Deployment (M5)

**Shared technical reference.** Use identical common source and documentation in both repositories. Record installed versions, selected image IDs, timings, resource identities, experiment outcomes and merge status in [environment profile](environment-profile.md) and [verification results](verification-results.md). The tracked manifests and scripts are authoritative. Technical implementation and individual milestone closure are distinct.

## 1. Objectives and scope

Deploy the existing Flask CI artifact to local Kubernetes; verify networking, configuration, probes, resource management, native recovery, rolling updates and reproducibility. M5 is operator-initiated deployment, not automatic Jenkins CD. M4 remains a separate Terraform-managed Docker deployment. Monitoring and AI-assisted diagnosis are later milestones.

## 2. Prerequisites

- Windows PowerShell 5.1, Git for Windows (including GNU `diff.exe`), Docker Desktop in Linux container mode, working WSL2 backend, `kubectl` with Kustomize support.
- Docker Desktop Kubernetes using the kubeadm single-node configuration and a local image store accessible to Kubernetes. Verify actual compatibility before deployment; do not switch image stores or reset a working cluster merely to match another installation.
- Existing successful `ai-devops-platform:ci-<build-number>` Linux/amd64 image; Terraform and initialized M4 state for default image resolution. Explicit image selection avoids the Terraform dependency in the scripts.
- Sufficient free RAM and disk space. Preserve Jenkins storage, M4 resources and existing images. Stop unused workloads only with operator approval.

## 3. Architecture

```mermaid
flowchart TD
    G[GitHub source] --> J[Jenkins CI tests and Buildx]
    J --> I[Local versioned image]
    I --> M[M4 Terraform Docker container]
    I --> D[M5 Deployment]
    O[Operator PowerShell] --> K[Kustomize public manifests]
    K --> D
    O --> S[Local Secret reconciliation]
    S --> D
    C[ConfigMap] --> D
    D --> R[ReplicaSet]
    R --> P[Application Pods]
    V[ClusterIP Service] --> P
    U[Loopback port-forward] --> V
    P --> H[HTTP health probes]
```

Text equivalent: CI creates a local image; M4 and M5 independently consume it. The M5 operator invokes PowerShell to validate public configuration and reconcile the Secret, then deploys the workload. The Deployment controls ReplicaSets and Pods; the Service selects ready application Pods. Port-forwarding provides temporary host access, not a permanent external endpoint.

## 4. Source layout

```text
kubernetes/
  base/
    namespace.yaml
    configmap.yaml
    deployment.yaml
    service.yaml
    kustomization.yaml
  overlays/
    local/kustomization.yaml
    local-runtime/                 # generated, ignored
  examples/secret.example.yaml
  scripts/deploy-kubernetes.ps1
  scripts/verify-kubernetes.ps1
  evidence/                        # local, ignored
```

Track the seven YAML files and two scripts. The base declares namespace and public resources; local references the base. The generated runtime overlay records the selected image and local Secret. The deployment script renders and applies public resources separately from Secret creation. Never apply the placeholder base or example Secret directly.

## 5. Cluster setup and baseline

Enable Kubernetes in Docker Desktop settings using kubeadm where available; wait until running. UI labels vary by installed version. From the repository root:

```powershell
docker context show
docker info --format '{{.OSType}}'
kubectl config current-context
kubectl --context=docker-desktop version
kubectl --context=docker-desktop get nodes -o wide
kubectl --context=docker-desktop get pods -A
kubectl --context=docker-desktop get --raw='/readyz'
```

Expected: Docker context `desktop-linux`, Linux engine, Kubernetes context `docker-desktop`, one Ready node, healthy system Pods and ready API. Inspect node pressure and available resources with `kubectl --context=docker-desktop describe node`. Do not reset Kubernetes or delete unrelated profiles. Verify M4 health independently before continuing.

## 6. Image selection and traceability

The Deployment uses `imagePullPolicy: Never`. Kubernetes must use the application image already available in the local container runtime. If the requested image is unavailable, the container cannot start and may report `ErrImageNeverPull`. This policy supports the local M5 deployment without requiring a container registry.


```powershell
$TF = '-chdir=infrastructure/terraform'
$ImageTag = terraform $TF output -raw application_image
if ($LASTEXITCODE -ne 0) { throw 'Image output unavailable' }
$ExpectedID = terraform $TF output -raw application_image_id
if ($LASTEXITCODE -ne 0) { throw 'Image identity unavailable' }
$LocalID = docker image inspect $ImageTag --format '{{.Id}}'
if ($LASTEXITCODE -ne 0 -or $LocalID -cne $ExpectedID) { throw 'Image mismatch' }
docker image inspect $ImageTag --format '{{.Os}}/{{.Architecture}}'
docker image inspect $ImageTag --format '{{index .Config.Labels "org.opencontainers.image.revision"}}'
```

Compare revision label with the Jenkins checkout revision, not necessarily current HEAD. For explicit selection use an existing supported tag, not `unconfigured`. The image pull policy `Never` prohibits registry pulls; missing local images fail rather than silently downloading. Local image identity is not proof of bit-for-bit build reproducibility.

## 7. Namespace

`ai-devops` isolates application resources logically, not as a complete security boundary. The deployment script creates it when absent and waits for Active. Inspect using `kubectl --context=docker-desktop get namespace ai-devops`. Namespace deletion removes all namespaced resources, including rollout history; never use it for ordinary updates.

## 8. Deployment

| Setting | Value |
|---|---|
| Name / container | `ai-devops-platform` / `application` |
| Replicas | 2 |
| Image | `ai-devops-platform:unconfigured` (replaced before apply) |
| Pull policy | Never |
| Strategy | RollingUpdate, maxSurge 1, maxUnavailable 0 |
| Revision history limit | 5 |
| Progress deadline / min ready | 180 s / 5 s |
| Termination grace | 30 s |
| Service account token | automount disabled |
| Privilege escalation | false |
| Linux capabilities | drop ALL; no added capabilities |
| Seccomp | RuntimeDefault |

The selector matches application name and component labels in the Pod template. Do not change immutable selectors in place. Deployment controls ReplicaSets, which maintain desired Pod count. A rollout deadline reports failure but does not automatically roll back.

## 9. Service and networking

`ai-devops-platform-service` is ClusterIP, TCP 5000 to named container port `http` (5000). DNS name: `ai-devops-platform-service.ai-devops.svc.cluster.local`. EndpointSlices expose selected Pod addresses and readiness.

```powershell
kubectl --context=docker-desktop -n ai-devops get svc,endpointslice
kubectl --context=docker-desktop -n ai-devops port-forward --address=127.0.0.1 service/ai-devops-platform-service 5002:5000
```

In a second terminal:

```powershell
(Invoke-WebRequest http://127.0.0.1:5002/ -UseBasicParsing).Content
Invoke-RestMethod http://127.0.0.1:5002/health
```

Expected root `AI DevOps Platform is running`; health HTTP 200 with status `healthy` and environment `development`. Stop port-forward with Ctrl+C. If port 5002 is occupied, choose a free local port. Port-forward selects a Pod; independent in-cluster DNS/Service tests are performed by the verification script.

## 10. ConfigMap

`ai-devops-platform-config` supplies `APP_ENV=development` and `APP_PORT=5000` through `envFrom`. Environment variables are captured at container startup. Updating the ConfigMap does not update existing process environment. Prefer an isolated temporary namespace and synthetic configuration for refresh experiments. Observe that an existing process retains its old environment after a ConfigMap or Secret update, then recreate the test Pod and verify the new values. Restore and recreate again; clean up only the test namespace. Do not change port independently of Service and probes.

```powershell
kubectl --context=docker-desktop -n ai-devops rollout restart deployment/ai-devops-platform
kubectl --context=docker-desktop -n ai-devops rollout status deployment/ai-devops-platform --timeout=240s
```

## 11. Secret management

The Opaque Secret `ai-devops-platform-secret` supplies `APP_SECRET_KEY` through `secretKeyRef`. The example contains only `REPLACE_WITH_LOCAL_SECRET`. Automation generates 32 cryptographically random bytes encoded as a 44-character Base64 string when needed. This is synthetic configuration; the current application does not use it for authentication.

| Local Secret | Cluster Secret | Deployment behavior |
|---|---|---|
| Absent | Absent | Generate local credential and create cluster Secret |
| Present | Absent | Reuse local credential and create cluster Secret |
| Present | Present, matching | Preserve both |
| Absent | Present | Stop; restore correct local file |
| Present | Present, mismatched | Stop; no automatic rotation |

Base64 is not encryption. Protect local plaintext and Kubernetes access. Do not print raw Secret YAML/JSON, full runtime renders, environment dumps or credential hashes. Rotation is a separate approved operation: securely back up the old local credential, prepare a new random value using the example structure, update the matching cluster Secret without printing content, restart the workload and verify consistency. Restore the old matching pair if recovery is required. Never commit either credential or backup.

## 12. Probes

The Deployment defines three Kubernetes container probe fields:

| YAML field | Purpose |
|---|---|
| `startupProbe` | Confirms successful application startup before readiness and liveness probes take effect. |
| `readinessProbe` | Determines whether the Pod is ready to receive Service traffic. Failure removes it from the ready endpoint set without directly restarting the container. |
| `livenessProbe` | Detects an unhealthy running container and triggers a container restart after the configured failure threshold. |

All three probes use the application `/health` HTTP endpoint through the named `http` container port.


All probes use HTTP `/health` on named port `http`.

| Probe | Initial delay | Period | Timeout | Failure threshold | Success threshold |
|---|---:|---:|---:|---:|---:|
| Startup | 0 | 5 s | 3 s | 12 | 1 |
| Readiness | 0 | 5 s | 3 s | 3 | 1 |
| Liveness | 0 | 10 s | 3 s | 3 | 1 |

Startup gates the other probes; readiness controls Service eligibility; liveness and startup failures can trigger container restart. Probe timing is not an exact outage guarantee. Docker HEALTHCHECK is separate from Kubernetes probes. Inspect Pod conditions, restart counts and events; exit 137 alone does not establish OOM.

## 13. Scaling and resources

Each container requests 100m CPU and 64Mi memory, with limits 250m CPU and 128Mi memory. Requests influence scheduling; CPU limits may throttle and memory limits may cause termination. QoS is Burstable. Check capacity before scaling; the reference experiment uses at most three replicas.

```powershell
kubectl --context=docker-desktop -n ai-devops scale deployment/ai-devops-platform --replicas=3
kubectl --context=docker-desktop -n ai-devops rollout status deployment/ai-devops-platform --timeout=240s
kubectl --context=docker-desktop -n ai-devops get pods -o wide
kubectl --context=docker-desktop -n ai-devops get endpointslice
```

Scale to three only if capacity permits. Restore two using the deployment script. Manual scaling differs from the common baseline, so full verification may fail its final drift check even with `-ExpectedReplicas 3`. No HPA or metrics server is required or claimed.

## 14. Native self-healing

With explicit approval, delete one selected application Pod gracefully, observe replacement by the same ReplicaSet and verify health. At one replica, a temporary absence of ready endpoints is possible. At two replicas, preserve the other ready Pod and observe recovery. Use an independent HTTP monitor when measuring availability; sampled success is not proof of continuous zero downtime. Restore the baseline using deployment automation. Never delete all Pods or unrelated resources for this experiment.

## 15. Rolling updates and rollback

Use two distinct verified local CI artifacts. Record image IDs, revision labels, current Deployment revision and health. Deploy the alternate artifact using `-ImageTag`, then verify with the same tag. For a controlled missing-image experiment, use a confirmed absent local tag in a deliberately scoped `kubectl set image` command (the normal script rejects it before mutation). Observe `ErrImageNeverPull`, old ready Pod retention and progress deadline. Undo to the known good revision, verify rollout, then restore the original artifact through the normal script.

```powershell
kubectl --context=docker-desktop -n ai-devops rollout history deployment/ai-devops-platform
# Set $GoodRevision to the inspected known-good revision before executing:
kubectl --context=docker-desktop -n ai-devops rollout undo deployment/ai-devops-platform --to-revision=$GoodRevision
kubectl --context=docker-desktop -n ai-devops rollout status deployment/ai-devops-platform --timeout=240s
```

Rollback creates a new revision; history is finite. Different tags may share filesystem layers and need not represent different features. No automatic rollback or continuous availability guarantee is claimed.

## 16. Intentional failure experiments

The table describes historical experiment variants and learning objectives, not mandatory repeated tests. Marker-controlled isolated exec probes were also used to distinguish startup and readiness failures; these are not the common HTTP probe definitions. Missing configuration recovery can occur automatically in the same Pod UID when the required object is created. Selector correction restores endpoints without restarting healthy Pods.

Run only in a trusted lab with explicit approval and a healthy baseline. Use isolated temporary Pods/Services for probe, missing configuration and selector experiments; do not alter the permanent Secret. Use the same verified local image, resource bounds and token-mount restriction. Clean up only resources created for the experiment.

| ID | Injection | Detection | Recovery |
|---|---|---|---|
| F01 | Readiness path returns 404 | Running but not Ready; no ready endpoints | Recreate test Pod with correct path |
| F02 | Liveness path returns 404 | Unhealthy/Killing events and restarts | Correct path and recreate |
| F03 | Startup path returns 404 | Startup not successful; restarts | Correct path and recreate |
| F04 | Delete sole application Pod | Replacement; possible zero ready endpoints | ReplicaSet recreates Pod |
| F05 | Delete one of two Pods | Surviving endpoint and replacement | ReplicaSet recreates Pod; restore two replicas |
| F06 | Missing image in rollout | ErrImageNeverPull; deadline failure | Preserve old ready workload |
| F07 | Undo failed rollout | Rollout history and health | Operator rollback to known-good revision |
| F08 | Temporary Pod references missing ConfigMap | CreateContainerConfigError | Create expected temporary ConfigMap |
| F09 | Temporary Pod references missing Secret | CreateContainerConfigError | Create expected temporary synthetic Secret privately |
| F10 | Temporary Service selector mismatch | Healthy Pod, no matching endpoints, HTTP failure | Correct selector after checking target identity |

F06 and F07 are related parts of one incident. Record observed evidence separately from inferred causes. These are deterministic Kubernetes and operator recovery experiments, not AI classification or remediation.

## 17. Automated deployment

From the repository root, run a child PowerShell process (process-scoped execution policy only, trusted reviewed script):

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\kubernetes\scripts\deploy-kubernetes.ps1 -ValidateOnly
if ($LASTEXITCODE -ne 0) { throw 'Validation failed' }
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\kubernetes\scripts\deploy-kubernetes.ps1
if ($LASTEXITCODE -ne 0) { throw 'Deployment failed' }
```

| Parameter | Default | Scope |
|---|---|---|
| Context | docker-desktop | Only supported context |
| ImageTag | empty | Terraform outputs or explicit existing local tag |
| TimeoutSeconds | 240 | 30–900 |
| ValidateOnly | false | Validation without persistent writes |

The script resolves the root relative to its own location, checks tools, contexts, node, source and ignored runtime paths; resolves and inspects the image; renders public manifests and validates them client-side; checks Secret state; performs server dry-runs; prepares local files, creates missing namespace and Secret, rechecks image identity, applies public resources and waits for rollout. Final verification requires desired, total, updated, ready and available replicas all equal two, unavailable replicas zero (omitted means zero), and observed generation equal to the current positive generation. If namespace is absent, validation-only performs namespace server validation rather than full namespaced server validation; normal deployment performs remaining checks after namespace creation. Failure returns nonzero; partial changes may remain and require inspection. No automatic destructive rollback or evidence generation.

## 18. Automated verification

Start the loopback port-forward from section 9 in a separate terminal and wait for two ready nonterminating Pods and matching endpoints before verification. Stop the port-forward afterwards. Pass the same full `-ImageTag` to deploy and verify if explicitly selected.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\kubernetes\scripts\verify-kubernetes.ps1 -CheckLocalAccess -LocalPort 5002
if ($LASTEXITCODE -ne 0) { throw 'Verification failed' }
```

| Parameter | Default | Scope |
|---|---|---|
| Context | docker-desktop | Only supported context |
| ImageTag | empty | Same selection as deployment |
| ExpectedReplicas | 2 | 1–3 |
| ExpectedEnvironment | development | development or staging |
| MaxRestartCount | 0 | 0–100 |
| CheckLocalAccess | false | Enable five host HTTP checks; start port-forward separately |
| LocalPort | 5002 | 1024–65535 |

Checks cover infrastructure, image identity, Deployment strategy, configuration, Secret consistency and Git protection, Pod ownership and runtime image, probes/resources, HTTP responses, Service/EndpointSlices, DNS and public drift. The accepted two-replica explicit-image baseline executes 88 checks with `-CheckLocalAccess -LocalPort 5002` (83 without host checks); count can vary with replicas and image selection. Host checks do not establish ownership of the listener; verify it is your port-forward. Fail-fast behavior means failures may stop before later checks. Exit 0 indicates all executed checks passed. Use a nonzero restart allowance only after investigating historical restarts. GNU diff is required; the script attempts to locate it via Git for Windows. Diff exit 0 means no public drift, 1 means differences, other codes indicate error. Never diff the full runtime overlay containing the Secret.

## 19. Deployment reproducibility

The reference experiment recreates only the application namespace on an existing cluster with the original local credential and image retained. This is destructive and not part of routine deployment. Before approval, enumerate all namespaced resource types, inspect resources, ensure no unrelated or persistent workloads, capture baseline and verify source/image/local configuration. Protect a recoverable encrypted backup of the local Secret (Windows DPAPI CurrentUser is one local option; verify decryption privately). Preserve M4 and Jenkins. Recheck exact context, namespace UID and inventory immediately before approved deletion. Delete only `ai-devops`, wait for absence, run validation-only and normal deployment, then verification. Compare new resource identities and equivalent behavior, not identical IPs. Repeat normal deployment twice and check stable resource identities, configuration and credential. Remove only temporary recovery backup after final acceptance and explicit approval. Ordinary deletion is not forensic erasure. Do not repeat this experiment merely to update documentation.

## 20. Cross-milestone regression

```powershell
python -m pytest -q
terraform '-chdir=infrastructure/terraform' state list
docker inspect ai-devops-platform-m4 --format '{{.State.Health.Status}}'
Invoke-RestMethod http://127.0.0.1:5001/health
docker volume ls --filter name=jenkins_home
```

Use configured M4 names and port if different. Expected passing pytest, preserved M4 state and container identity, healthy endpoint and retained Jenkins volume. Compare actual baseline inventories; Kubernetes-managed containers naturally change during recreation. Preserving Jenkins is not equivalent to rerunning CI.

## 21. Evidence management

Keep sanitized consolidated reports in ignored `kubernetes/evidence/`. Record image identities, non-sensitive resource identities, check outcomes, timing methodology, experiment observations and limitations in individual records. Archive historical evidence with an integrity inventory if needed; verify before removing duplicates. Do not create repetitive evidence files for every read-only check. Do not publish credential values, hashes or raw Secret manifests.

## 22. Troubleshooting

| Symptom | Inspect / correction |
|---|---|
| Wrong context or unavailable API | Check Docker Desktop, context and node readiness; do not reset automatically |
| ErrImageNeverPull | Verify selected local tag and image-store visibility |
| CreateContainerConfigError | Inspect Pod events and required configuration names, not Secret values |
| Running but not Ready | Inspect probe path, port, health and events |
| Restart count increased | Inspect previous logs, events, resource pressure and container state; establish cause before allowing historical restarts |
| Service unavailable | Check selectors, ready endpoints, DNS and port mapping |
| Public diff fails | Check GNU diff availability and restore intended baseline |
| Secret mismatch | Restore matching local configuration; do not bypass guard |
| Rollout deadline exceeded | Inspect ReplicaSets and events; explicitly recover to known-good artifact |

## 23. Security and maintenance

Keep runtime overlay, evidence, actual Secret files, kubeconfig, `.env`, Terraform state and local variables out of Git. Exclude `kubernetes/` from application Docker build context. Use loopback port-forwarding; do not expose Docker TCP without authentication. Restrict Kubernetes and Docker access to trusted operators. Never run blanket prune, cluster reset, namespace deletion or Terraform destroy as routine troubleshooting. The current Flask development server and local single-node cluster are not production hardened.

## 24. Final verification and Git workflow

- [ ] Correct context, Ready node and healthy system components.
- [ ] Exact local CI image and runtime identity verified.
- [ ] Two ready nonterminating replicas, correct configuration, probes, resources, Service and endpoints.
- [ ] HTTP and DNS checks pass; public diff clean; Secret consistency verified privately.
- [ ] Failure experiments, automation negative tests and reproducibility documented individually.
- [ ] M4 and Jenkins resources preserved; pytest passes.
- [ ] Common documents reviewed against actual source; individual evidence separated.
- [ ] Git protection checked; no sensitive files staged.

Use the approved current milestone feature branch; branch names may differ between members. Review `git status`, `git diff --check`, and stage explicit common files and approved documentation only. Review `git diff --cached --stat` and `git diff --cached --check` before committing. Push the feature branch, open a Pull Request to main, review and merge only after acceptance. Synchronize local main and verify final state. Record actual PR and commit identifiers individually. Do not stage the entire runtime directory.

## 25. Limitations and future enhancements

Single-node local Kubernetes, existing image and installed tools; not fresh-machine provisioning, multi-node HA, registry publishing or automatic Jenkins deployment. PowerShell 7 requires independent verification. Fresh Secret generation was verified during reconciliation; fresh-machine provisioning was not. No production Secret manager, encryption-at-rest guarantee, ingress/TLS, HPA, integrated Prometheus/Grafana or AI-driven remediation. Sampled HTTP success does not prove zero downtime. Cross-repository source equivalence and individual Git closure require separate verification. M6 introduces monitoring; M7 AI analysis; M8 integrated failure/recovery; M9 end-to-end validation.

Related: [README](../README.md), [architecture](architecture.md), [project overview](project-overview.md), [M3 guide](jenkins-cicd.md), [M4 guide](infrastructure-automation.md).
