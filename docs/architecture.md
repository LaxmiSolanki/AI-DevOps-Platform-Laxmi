# AI DevOps Platform — Architecture

**Shared documentation:** Maintained identically in both group repositories.

**Implementation baseline:** M5 local Kubernetes deployment, documentation baseline 14 December 2026. Individual source revisions, environment settings and experimental evidence are recorded in [environment profile](environment-profile.md) and [verification results](verification-results.md). Documentation and final verification/merge are tracked separately for each repository. The tracked implementation files are authoritative.

## 1. Purpose and scope

The platform aims to combine reusable DevOps automation, infrastructure provisioning, deployment, observability and AI-assisted troubleshooting. Flask is the current reference workload, not the intended permanent boundary of the platform. M3 implements continuous integration through Jenkins, including local Docker image generation. Registry publishing, automated deployment and AI analysis are not implemented by this pipeline.

## 2. Implemented architecture (M1–M3)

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

Both members supplied successful final default-parameter builds and passing local health tests. The final image revision labels match their respective checked-out commits. Earlier application runtime checks established endpoint and health-check behavior; subsequent runtime verification is recorded in the individual verification results. See [verification results](verification-results.md) for actual image tags, IDs, timings, cleanup observations, preserved image inventories and any inferred experiment classifications. Do not treat one repository's evidence as proof of the other's results.

The configuration and test gates prevent subsequent packaging when validation or tests fail. Recovery follows manual restoration of correct source or valid input parameters; consult individual verification records for the observed experiments. Automatic remediation is not implemented.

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

## 9. Target architecture and milestone boundaries

The following diagram is the planned direction, not a claim of implemented integrations.

```mermaid
flowchart TD
    A[Application source and deployment contract] --> B[CI: Jenkins tests and image build]
    B --> C[Planned artifact registry and deployment automation]
    D[Future Kubernetes infrastructure integration] --> E[Kubernetes environment]
    C --> E
    E --> F[Running application]
    F --> G[Planned logs metrics and health collection]
    G --> H[Planned Prometheus Grafana and AI analysis]
    H --> I[Root cause hypotheses and remediation recommendations]
    I --> J[Validated recovery workflow]
    J --> E
```

Text equivalent: CI → planned registry and integrated deployment automation → Kubernetes → application → operational evidence → AI-assisted analysis → validated recovery. M4 implements Terraform and Ansible for local Docker infrastructure; their direct Kubernetes integration remains planned. M5 uses independent PowerShell and Kustomize automation.

| Milestone | Architectural responsibility | Current status |
|---|---|---|
| M0–M2 | Repository, reference workload, tests and containerization | Completed |
| M3 | Jenkins CI, quality gates and local image generation | Completed; see individual closure records |
| M4 | Infrastructure automation | Completed; see individual closure records |
| M5 | Kubernetes deployment | Implemented; individual closure tracked separately |
| M6 | Integrated monitoring and observability | Planned |
| M7 | AI-powered analysis | Planned |
| M8 | Failure simulation and recovery integration | Planned |
| M9 | End-to-end integration and final validation | Planned |

The platform should remain modular and local-first. The two independent installations use the same architecture, not a shared Jenkins controller or shared Docker image store. Cloud deployment is a potential future target, not a prerequisite for the present CI workflow. AI-assisted onboarding and troubleshooting should be validated before operational use.

## 10. Related documentation

- [Repository README](../README.md)
- [Jenkins CI/CD setup and operating guide](jenkins-cicd.md)
- [Project overview](project-overview.md)
- [Authoritative Pipeline source](../Jenkinsfile)
- [Custom Jenkins image definition](../jenkins/Dockerfile)
- Application image definition: root `Dockerfile` or `dockerfile`, as tracked in the current repository.
- [Individual environment profile](environment-profile.md)
- [Individual verification results](verification-results.md)


## 11. Implemented M4 architecture

M4 adds manually initiated local infrastructure deployment through Terraform and Ansible. Jenkins continues to produce the local image; it does not trigger M4 automatically.

```mermaid
flowchart TD
    A[Local Jenkins image] --> B[Terraform plan and approval]
    B --> C[Docker network and container]
    C --> D[Terraform outputs]
    D --> E[PowerShell JSON export]
    E --> F[Ansible in Ubuntu WSL]
    F --> G[Private operational JSON]
    F --> H[Docker and HTTP verification]
    H --> I[Final Terraform convergence]
```

Terraform owns resource lifecycle; Ansible owns the private operational JSON and performs read-only Docker inspection and HTTP checks. The Windows orchestrator converts the repository path to WSL form, validates both Linux Docker connections, and invokes the exporter and Bash runner. The runner validates 14 variables, checks playbook syntax, and captures the execution log. The existing image is read by tag and deployed by image ID. No image resource is managed or deleted by Terraform. The loopback binding protects the local application from ordinary external access; both Windows and Ubuntu must be able to reach the endpoint. WSL networking is environment-dependent.

See [infrastructure automation](infrastructure-automation.md).

## 12. Implemented M5 architecture

```mermaid
flowchart TD
    I[Retained local Jenkins image] --> P[Manually initiated PowerShell deployment]
    B[Shared Kustomize base and local overlay] --> G[Ignored generated image overlay]
    P --> G
    G --> V[Render and validate]
    V --> D[Kubernetes Deployment]
    C[ConfigMap] --> D
    D --> A[Two application Pods]
    S[ClusterIP Service] --> A
    W[Loopback port forwarding] --> S
    A --> H[Startup readiness and liveness probes]
    A --> Q[Read-only verification script]
    I --> T[Independent M4 Terraform Docker deployment]
```

The deployment script checks the local image before generating the overlay; it applies the namespace before server-side validation, applies the rendered resources and waits for rollout. It is not atomic and has no automatic rollback. The verification script checks desired and observed replica state, ready EndpointSlice Pod identities, ConfigMap values, local Pod health, DNS and Service HTTP connectivity. Optional host checks require an active port-forward session. Port forwarding selects a backing Pod and is not a Service load-balancing test.

The current contract fixes resource names, namespace, environment, port and two replicas. Both replicas run on a single node, so this is not node-level high availability. Local-only image policy is `Never`. Security settings disable token automount and privilege escalation, drop capabilities and enable RuntimeDefault seccomp; non-root execution and Secret resources are not implemented. M4 ownership remains independent. See [Kubernetes guide](kubernetes-deployment.md).
