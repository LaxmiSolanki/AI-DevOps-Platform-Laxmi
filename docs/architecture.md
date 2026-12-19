# AI DevOps Platform — Architecture

**Shared documentation:** Maintained identically in both group repositories.

**Implementation baseline:** M1–M5 reference architecture. Both members passed common M5 technical acceptance on 19 December 2026; formal Git closure is recorded separately. Individual source revisions, environment settings and experimental evidence are recorded in [environment profile](environment-profile.md) and [verification results](verification-results.md). Documentation and final verification/merge are tracked separately for each repository. The tracked implementation files are authoritative.

## 1. Purpose and scope

The platform aims to combine reusable DevOps automation, infrastructure provisioning, deployment, observability and AI-assisted troubleshooting. Flask is the current reference workload, not the intended permanent boundary of the platform. M3 implements continuous integration through Jenkins, including local Docker image generation. Registry publishing and AI analysis are not implemented by this pipeline. M4 adds separately invoked local deployment and recovery automation using Terraform and Ansible. M5 adds an independent local Kubernetes deployment using the selected local CI image.

## 2. Implemented CI architecture (M1–M3)

```mermaid
flowchart TD
    A[Developer: Windows and VS Code] --> B[GitHub feature branch]
    B --> C[Jenkins pipeline from SCM]
    P[Build parameters] --> C
    C --> D[Checkout]
    D --> E{Validate configuration}
    E -->|Invalid| F[Failure result and console log]
    E -->|Valid| G[Verify Git Docker and Buildx]
    G --> H[Temporary Python test container]
    H --> I{pytest result}
    I -->|Fail| J[Cleanup attempt and failure result]
    I -->|Pass| K[Cleanup attempt]
    K --> L[Buildx local image build]
    L --> M[Versioned image and Git revision label]
    M --> N[Success result and console log]
    G -->|Error| F
    L -->|Error| F
```

Text equivalent: GitHub source and build parameters → checkout → configuration gate → environment checks → test gate → cleanup attempt → Buildx → local image. Failed gates stop subsequent stages.

Each member runs an independent Jenkins controller and job on their own computer. The controller executes the job on its local node. Builds are manually requested in the verified workflow; automatic GitHub webhook triggering has not been demonstrated. It checks out GitHub source code into its workspace, copies the test inputs to a temporary container and invokes the host Docker Engine through the mounted Unix socket. The build output is loaded into the local Docker image store; it is not published or deployed automatically.

## 3. Deployment topology and trust boundary

```mermaid
flowchart LR
    U[Developer browser] -->|Configured host web port| J
    R[GitHub repository] -->|Git checkout| J
    subgraph H[Windows host with Docker Desktop Linux engine]
        J[Jenkins container: Java 21 and Docker CLI plus Buildx]
        V[(jenkins_home named volume)]
        S[Docker socket]
        E[Docker Engine and BuildKit]
        T[Temporary Python test container]
        I[(Local application image store)]
        J --- V
        J --> S --> E
        E --> T
        E --> I
    end
```

Text equivalent: browser → Jenkins web port; Jenkins → persistent volume and Docker socket; socket → host engine → temporary test containers and local images.

| Component | Common configuration |
|---|---|
| Docker Desktop / Engine | Linux container mode; installed versions in environment profile |
| Jenkins | Java 21 LTS-based controller; installed version in environment profile |
| Java | Java 21 LTS |
| Jenkins image | `ai-devops-jenkins:lts-jdk21-buildx` |
| Jenkins Docker CLI / Buildx | Installed in custom image; versions in environment profile |
| Linux BuildKit | Host engine builder; version in environment profile |
| Web UI | `http://localhost:<host-port>`; use environment profile for the host port mapped to container 8080 |
| Inbound agent port | Host 50000 to container 50000; no separate agent demonstrated |
| Persistent storage | `jenkins_home` mounted at `/var/jenkins_home` |
| Docker access | Host Docker socket or Desktop proxy bind mounted read/write at `/var/run/docker.sock`; actual source in environment profile |
| Restart policy | `unless-stopped` |
| Effective Jenkins user | root, overriding image default `jenkins` |

The test containers are created by the host engine, not by a separate Docker daemon running inside Jenkins. The controller and test containers are distinct containers. The volume preserves Jenkins jobs, configuration and build history across replacement when reused correctly. Never run two controllers using the same Jenkins home concurrently.

## 4. Application contract and source layout

| Path | Responsibility |
|---|---|
| `app/` | Flask source, including `app/main.py` |
| `tests/` | pytest tests, currently `test_health.py` |
| `requirements.txt` | Python dependencies |
| `pytest.ini` | Test discovery and Python import path |
| `Dockerfile` or `dockerfile` | Root application image definition; use exact tracked spelling |
| `.dockerignore` | Excludes development artifacts and local environment file from build context |
| `.env.example` | Non-secret example environment configuration |
| `Jenkinsfile` | Version-controlled declarative CI workflow |
| `jenkins/Dockerfile` | Custom Jenkins infrastructure image definition |
| `docs/` | Common project and operating documentation plus individual environment and verification records |
| `config/` | Reserved configuration directory |
| `infrastructure/terraform/` | Docker infrastructure declarations, variables, outputs and provider lock |
| `infrastructure/ansible/` | Local inventory, playbooks, environment setup and verification roles |
| `infrastructure/scripts/` | PowerShell orchestration, variable export and Bash execution |
| `infrastructure/evidence/` | Git-ignored generated variables and local verification evidence |

The reference application exposes `GET /` and `GET /health`. The existing automated test checks HTTP 200 and JSON status `healthy` using Flask's test client. The default application environment is `development`, and port 5000 is used by the Docker health check. The current test does not assert the returned environment field. Tests do not require a published host port.

## 5. CI control flow and data flow

| Stage | Inputs and processing | Output / gate |
|---|---|---|
| Checkout | GitHub branch and SCM configuration | Source revision and workspace files |
| Validate Configuration | Resolved build parameters, local image name pattern, Dockerfile existence and resolved path | Reject unsupported input before testing |
| Verify Environment | Git, Docker client/server and Buildx commands | Stop on command failure |
| Automated Tests | Selected Python image, application, tests, requirements and pytest configuration | pytest exit status; cleanup attempted via shell EXIT trap |
| Build Docker Image | Checked-out source, selected Dockerfile, image name, Jenkins build number | Local image with revision label; stop on build failure |
| Post actions | Overall pipeline result | Success or failure message and console evidence |

The test stage creates an isolated container, copies the required files using `docker cp`, installs dependencies, runs pytest and attempts container removal via the EXIT trap. A nonzero test/container command stops the pipeline. On successful execution, the container exit status is explicitly inspected. With `set -e`, a failed attached container command can terminate the shell before that inspection; failure still propagates and the trap attempts cleanup.

## 6. Reusable configuration

| Parameter | Default | Supported scope |
|---|---|---|
| `TEST_IMAGE` | `python:3.13-slim` | Python 3.13 or 3.12 slim choices; 3.12 not yet tested |
| `IMAGE_NAME` | `ai-devops-platform` | Restricted local lowercase repository names |
| `DOCKERFILE_PATH` | Actual tracked root filename (`Dockerfile` or `dockerfile`) | Existing relative file resolving within the workspace |
| `APP_ENV` | `development` | `development` or `testing` in the temporary test container |

The application filename is case-sensitive on Linux. Each repository uses its own tracked spelling in both the parameter default and environment fallback; no source rename is required.

The environment block resolves parameters explicitly from `params`, falling back only for null values. The job disables concurrent builds of itself. The final application image still uses its Dockerfile runtime defaults. The selected testing image does not change the application Dockerfile base image.

This design supports configuration-driven execution under the current Python application contract. It does not yet implement automatic language detection, arbitrary test commands or universal application onboarding.

## 7. Artifact traceability and failure handling

The application image tag is `<IMAGE_NAME>:ci-<BUILD_NUMBER>`. The OCI label `org.opencontainers.image.revision` stores the full checked-out Git commit. Compare this label with the Jenkins checkout revision, or local HEAD when it represents the same commit. Build numbers are job-local; the revision label provides source traceability, not proof of bit-for-bit reproducibility.

| Scenario | Expected architectural behavior |
|---|---|
| Successful CI baseline | Versioned local application image created |
| Intentional pytest assertion failure | Pipeline fails; image build skipped |
| Correct test restored | Tests and packaging succeed |
| Default parameters | All five stages succeed |
| Alternative name and testing environment | Selected image name and test environment used |
| Invalid image name | Validation fails before tests or packaging |
| Valid defaults restored | Successful local image build with revision label |

Both members supplied successful final default-parameter builds and passing local health tests. The final image revision labels match their respective checked-out commits. M4 reuses a selected successful local CI image and checks its runtime health and revision label. Consult each member’s verification record for the selected artifact and actual results. See [verification results](verification-results.md) for actual image tags, IDs, timings, cleanup observations, preserved image inventories and any inferred experiment classifications. Do not treat one repository's evidence as proof of the other's results.

The configuration and test gates prevent subsequent packaging when validation or tests fail. Recovery follows manual restoration of correct source or valid input parameters; consult individual verification records for the observed experiments. M4 adds operator-approved infrastructure remediation outside the CI pipeline; autonomous remediation is not implemented.

## 8. Security, reliability and limitations

- The root controller and writable Docker socket provide powerful host-level Docker access. Use only in a controlled, trusted academic environment; restrict job configuration and build permissions. Parameter validation is not a sandbox for untrusted source or Dockerfiles.
- The current web and agent ports are published on all host interfaces. Restrict network access; a fresh local-only deployment can bind the web port to loopback and omit the agent port when unused.
- Keep credentials and actual `.env` files out of Git and console output. Protect Jenkins home and its backups; do not publish backup archives.
- Protect the controller backup and verify archive readability. A complete restore has not been demonstrated in the available evidence; record individual backup verification in the environment profile or verification results.
- Python dependencies and mutable base-image tags are not fully pinned. Identical source revisions do not guarantee identical image bytes or dependencies.
- Container cleanup is best effort; daemon failures or abrupt interruption may leave resources. Inspect before removal and preserve unrelated containers.
- The application health check uses port 5000. Changing the runtime port requires coordinated health-check configuration.
- Fresh-job parameter initialization, Python 3.12, alternative Dockerfile selection and a second application are not independently verified. Configuration validation is not exhaustive.
- The local Jenkins setup is not a production-hardened architecture. Production agents, isolation, credentials, artifact retention, deployment controls and security scanning remain future improvements.

## 9. M4 local infrastructure and configuration architecture

```mermaid
flowchart TD
    J[Jenkins CI] --> I[(Existing local versioned image)]
    O[Operator on Windows] --> P[deploy-platform.ps1]
    P --> T[Terraform init validate plan]
    T --> G{Changes required?}
    G -->|Yes| A[Review and explicit APPLY approval]
    G -->|No| X[Export Terraform outputs]
    A --> R[Apply saved plan]
    I --> R
    R --> N[Dedicated Docker bridge network]
    N --> C[Application container]
    R --> X
    X --> B[run-ansible.sh in Ubuntu WSL2]
    B --> S[Ansible environment_setup]
    S --> M[Private platform.json manifest]
    S --> V[Ansible platform_verify]
    C --> V
    V --> F[Final Terraform plan and HTTP check]
```

Text equivalent: the operator invokes the deployment script; Terraform validates and plans, applies only after explicit approval when changes exist, and exports current deployment outputs. WSL runs Ansible to prepare the manifest and verify the actual Docker and HTTP state. The script then requires a no-change Terraform plan and healthy application response.

| Layer | Ownership and interface |
|---|---|
| Windows PowerShell | `deploy-platform.ps1` coordinates the workflow; `export-ansible-vars.ps1` exports 14 variables from 13 Terraform outputs and an identity verification flag |
| Terraform | `kreuzwerker/docker` 3.6.2, locked dependencies; manages the dedicated bridge network and container via Docker Desktop named pipe by default |
| Docker image | Existing local Jenkins CI artifact, referenced via a data source; not created or destroyed by Terraform |
| Container | Default `ai-devops-platform-m4`, internal port 5000, loopback binding `127.0.0.1:5001`, development environment, `unless-stopped` restart policy |
| Network | Default `ai-devops-m4-network`, local bridge; subnet assigned by Docker unless explicitly configured |
| Ubuntu WSL2 | Non-root control user; same Docker Linux engine via Desktop integration; Bash validates exported inputs and runs Ansible |
| Ansible | `environment_setup` writes `~/.ai-devops-platform/m4/platform.json` (directory 0700, file 0600); `platform_verify` checks runtime and Terraform resource identities |
| Evidence | Local ignored JSON variables and logs; individual results documented separately |

The operational manifest is not Flask runtime configuration. Terraform owns the runtime environment and infrastructure; Ansible owns the manifest and verification. Jenkins is not automatically invoked by M4 and does not own the M4 resources. The scripts use configurable distribution and Terraform values rather than individual image tags or machine paths.

### 9.1 Recovery and consistency

| Scenario | Detection | Recovery design |
|---|---|---|
| Wrong expected container identity | Ansible identity assertion | Restore correct exported input |
| Application outage | HTTP request and Ansible running-state assertion; Terraform refresh | Review and approve container recreation when required |
| Manifest drift | Ansible check/diff and content assertion | Apply environment setup role to restore template |
| Restart policy drift | Ansible assertion and Terraform plan | Review and approve in-place reconciliation where planned |
| Dedicated infrastructure teardown | Reviewed Terraform destroy plan and unavailable endpoint | Recreate network and container using unified deployment |
| Healthy repeat execution | Terraform plan and Ansible recap | Skip infrastructure apply and preserve existing resources |

The reference M4 implementation exercised these scenarios. Individual evidence records determine which experiments are verified for each installation. Resource IDs may change during recreation; equivalent configuration and health, not identical IDs, define reproducibility. Recovery is operator-approved, not continuously monitored or autonomous.

### 9.2 M4 safety and limitations

- Keep actual tfvars, state, saved plans, provider caches, generated variables and evidence out of Git; track the provider lock and example variables.
- Review exact resource actions before approval. A saved destroy plan must affect only the dedicated stateless M4 resources; preserve images, volumes, Jenkins and unrelated networks and containers.
- Docker access is privileged. Do not expose an unauthenticated Docker TCP endpoint or use untrusted playbooks. Explicitly set `ANSIBLE_CONFIG` on the Windows-mounted project directory after reviewing it.
- Plan-only mode does not execute apply, but provider refresh can have side effects: the reference stopped-container experiment observed disappearance of the stopped container during planning. Do not assume planning is universally read-only.
- Ansible check mode predicts manifest changes without writing them; later assertions may fail against the unchanged drifted file. Normal execution restores it.
- Reproducibility relies on installed prerequisites and the existing image; fresh-machine provisioning, registry publishing, production secrets management, remote state, continuous monitoring, autonomous remediation and automatic rollback are not demonstrated.

## 10. Target architecture and milestone boundaries

The following diagram is the planned direction, not a claim of implemented integrations.

```mermaid
flowchart TD
    A[Application source and deployment contract] --> B[CI: Jenkins tests and image build]
    B --> C[Planned artifact registry and deployment automation]
    D[Local M4 Terraform and Ansible foundation] --> E[Local Kubernetes environment; separate from M4]
    C --> E
    E --> F[Running application]
    F --> G[Planned logs metrics and health collection]
    G --> H[Planned Prometheus Grafana and AI analysis]
    H --> I[Root cause hypotheses and remediation recommendations]
    I --> J[Validated recovery workflow]
    J --> E
```

Text equivalent: CI → planned registry and deployment automation → Kubernetes → application → operational evidence → AI-assisted analysis → validated recovery. M4 establishes local Terraform and Ansible automation; M5 uses a separate Kubernetes environment with the same selected local image.

| Milestone | Architectural responsibility | Current status |
|---|---|---|
| M0–M2 | Repository, reference workload, tests and containerization | Completed |
| M3 | Jenkins CI, quality gates and local image generation | Technical scope implemented; individual closure in verification records |
| M4 | Local infrastructure automation and recovery | Reference workflow implemented; individual verification and closure tracked separately |
| M5 | Kubernetes deployment | Common technical acceptance passed; individual Git closure tracked separately |
| M6 | Integrated monitoring and observability | Planned |
| M7 | AI-powered analysis | Planned |
| M8 | Failure simulation and recovery integration | Planned |
| M9 | End-to-end integration and final validation | Planned |

The platform should remain modular and local-first. The two independent installations use the same architecture, not a shared Jenkins controller or shared Docker image store. Cloud deployment is a potential future target, not a prerequisite for the present CI workflow. AI-assisted onboarding and troubleshooting should be validated before operational use.

## 11. Related documentation

- [Repository README](../README.md)
- [Jenkins CI/CD setup and operating guide](jenkins-cicd.md)
- [Project overview](project-overview.md)
- [Infrastructure automation guide](infrastructure-automation.md)
- [Kubernetes deployment guide](kubernetes-deployment.md)
- [Authoritative Pipeline source](../Jenkinsfile)
- [Custom Jenkins image definition](../jenkins/Dockerfile)
- Application image definition: root `Dockerfile` or `dockerfile`, as tracked in the current repository.
- [Individual environment profile](environment-profile.md)
- [Individual verification results](verification-results.md)

## M5 implemented Kubernetes reference architecture

- Docker Desktop Kubernetes hosts the reference workload in namespace `ai-devops` using Kustomize, a Deployment and a ClusterIP Service.
- ConfigMaps and a locally managed Opaque Secret supply configuration; startup, readiness and liveness probes use `/health`.
- Manual scaling, native self-healing, rolling updates, rollback and controlled failure experiments form the verification procedure.
- PowerShell scripts validate, deploy and verify the selected existing local CI image. The default image is resolved from Terraform outputs; M4 resources remain separate.
- Namespace recreation and repeated deployment test reproducibility and idempotency. Individual results and closure are recorded separately.

```text
Existing local CI image (Terraform outputs or explicit tag)
    -> PowerShell validation and Kustomize public manifests
    -> Namespace + ConfigMap + protected local Secret
    -> Deployment -> ReplicaSet -> Pods (port 5000)
    -> ClusterIP Service -> local port-forward (5002)
    -> Automated verification of health, identity and configuration
```

M4 Terraform/Ansible resources remain independent. Jenkins is not automatically invoked. Native Kubernetes recovery is not AI-driven remediation. No registry, HPA, integrated monitoring or production availability guarantee is implemented. Reproducibility covers an existing local cluster with retained prerequisites, not a fresh machine.

The reconciled baseline uses two replicas, 3-second HTTP probe timeouts, CPU requests/limits of 100m/250m and memory requests/limits of 64Mi/128Mi per container. Service account token mounting and privilege escalation are disabled; all Linux capabilities are dropped and seccomp uses RuntimeDefault. The common verifier executes 88 checks with host access enabled for the accepted two-replica explicit-image baseline. Both members have passed this runtime baseline; documentation synchronization, final equivalence and Git closure remain separate gates.

See [Kubernetes deployment guide](kubernetes-deployment.md) for configuration, verification and recovery. Actual results belong in the individual verification records.
