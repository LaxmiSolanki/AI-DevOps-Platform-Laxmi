# AI DevOps Platform — Project Overview

- **Project type:** Academic final-year project.
- **Group members:** Laxmi Solanki and Upasana Parmar.
- **Shared documentation:** Identical in both independently maintained repositories.
- **Technical baseline:** 19 December 2026; M0–M5 foundation, including M4 local infrastructure automation and the verified common M5 Kubernetes implementation. Individual verification, documentation and merge status are tracked separately for each repository.

Use the [environment profile](environment-profile.md) for local settings and [verification results](verification-results.md) for individual evidence. The tracked implementation files in each repository are authoritative. These individual reference files were introduced in M3.9.6.

## 1. Project Objective

The objective is to develop a modular AI-assisted DevOps platform that progressively integrates automated testing, application packaging, infrastructure provisioning, deployment, observability and intelligent troubleshooting.

The platform aims to reduce repetitive manual effort involved in building, deploying, monitoring and diagnosing supported applications. The current Flask application is a reference workload for establishing the platform foundation, not the intended final product or a permanent framework restriction.

Specific objectives:

- Establish a version-controlled and reproducible development workflow.
- Automate application testing and Docker image generation through Jenkins.
- Standardize supported application inputs through a deployment contract.
- Provision and verify local infrastructure using Terraform and Ansible; deploy the reference workload to local Kubernetes.
- Collect operational logs, metrics and health information.
- Explore AI-assisted failure classification, root cause hypotheses and remediation recommendations.
- Evaluate the integrated platform through controlled failure and recovery experiments.

## 2. Problem Statement

Modern applications require frequent changes, testing, deployment and operational maintenance. When a failure occurs, developers often need to inspect multiple tools, identify affected services, correlate logs and metrics, determine possible causes, apply a correction and verify recovery.

Manual workflows may introduce inconsistent configuration, delayed failure detection, unnecessary builds and repeated troubleshooting effort. Different application runtimes and deployment requirements also make a single rigid pipeline difficult to reuse.

This project investigates how standardized application contracts, automated quality gates, containerization, monitoring and AI-assisted analysis can work together to improve the consistency and efficiency of these workflows. It does not assume that every application can be onboarded without configuration or that AI-generated diagnoses are always correct.

## 3. Proposed Solution

The proposed platform separates the application workload from the DevOps infrastructure. GitHub provides version-controlled source; Jenkins validates configuration, tests supported workloads and builds Docker images. M4 introduces local infrastructure provisioning and configuration verification through Terraform and Ansible. M5 adds local Kubernetes deployment; later milestones introduce monitoring and AI-assisted analysis of operational evidence.

Both members independently implement the entire project using a shared technical design, rather than sharing one running Jenkins controller or Docker image store. The design is local-first and incremental. Each milestone establishes a working baseline before additional components are integrated. Configuration changes should be version-controlled where practical, and automated quality gates should prevent unsuitable changes from advancing.

The M3 CI pipeline ends at a versioned image in the local Docker image store. M4 separately consumes that image through an operator-initiated deployment workflow. Registry publishing, automatic CI-triggered deployment, integrated monitoring and AI remediation are not yet implemented.

## 4. Major Features

| Feature | Current status |
|---|---|
| GitHub repository and feature-branch workflow | Completed (M0) |
| Flask reference application and health endpoint | Verified (M1) |
| Python environment and pytest | Verified (M1) |
| Docker packaging, health check and runtime verification | Verified (M2) |
| Containerized Jenkins with persistent storage and Docker access | Verified (M3) |
| GitHub checkout and isolated automated tests | Verified (M3) |
| Buildx image generation with build-number tags and Git revision labels | Verified (M3) |
| Parameterized CI and invalid configuration rejection | Verified within recorded experimental scope (M3); see individual evidence |
| Controlled test failure and manual recovery | Recorded M3 experiments; see individual evidence |
| Local Docker infrastructure provisioning, configuration management and verification | Implemented reference design (M4); see individual evidence |
| Parameterized deployment, drift detection, recovery and reproducibility | Implemented reference design (M4); see individual evidence |
| Kubernetes deployment | Common technical acceptance passed (M5); Git closure tracked separately |
| Integrated monitoring and observability | Planned (M6) |
| AI-powered DevOps analysis | Planned (M7) |
| Integrated failure simulation and recovery | Planned (M8) |
| End-to-end validation | Planned (M9) |

The current test checks HTTP 200 and the JSON status `healthy` from `/health`. It does not independently assert the environment field or provide comprehensive application test coverage.

## 5. Technology Stack

| Technology | Role | Status |
|---|---|---|
| Python 3.13 / Flask | Reference application | Implemented |
| pytest / python-dotenv | Automated testing and environment configuration | Implemented |
| Git / GitHub | Source control and collaboration | Implemented |
| Docker Desktop / Docker Engine | Linux container execution and image storage | Implemented |
| Jenkins / Java 21 | CI orchestration | Implemented |
| Docker Buildx / BuildKit | Application image generation | Implemented |
| Terraform / Docker provider | Local container and network provisioning | Implemented (M4) |
| Ansible / Ubuntu WSL2 | Operational configuration and platform verification | Implemented (M4) |
| PowerShell / Bash | Operator-initiated deployment and integration | Implemented (M4) |
| Kubernetes / Kustomize | Container orchestration | Reference implemented (M5) |
| Prometheus / Grafana | Metrics collection and visualization | Planned |
| AI/LLM components | Evidence analysis and troubleshooting assistance | Planned |

FastAPI and other application frameworks are possible future workloads, not required dependencies of the present implementation. AWS is a possible future deployment target, not a requirement of M3 or M4.

## 6. High-Level Architecture

### Implemented workflow

```text
Developer / Git
    -> GitHub feature branch
    -> Jenkins Pipeline from SCM (manual build request)
    -> Checkout
    -> Validate Configuration
    -> Verify Environment
    -> Automated Tests (temporary Python container)
    -> Build Docker Image (Buildx)
    -> Local versioned image + Git revision label
```

Invalid configuration and failed tests stop the subsequent packaging stage. Jenkins records the build result and console output. Temporary test-container removal is attempted through an EXIT trap. Reported container inventories confirm cleanup in the observed runs; cleanup is best effort, not guaranteed after abrupt interruption. Automatic webhook triggering has not been demonstrated.

### Implemented M4 extension

```text
Existing local CI image
    -> Operator invokes deploy-platform.ps1
    -> Terraform init / validation / plan review
    -> Approved apply when changes are required
    -> Dedicated Docker bridge network and application container
    -> Terraform outputs exported as Ansible JSON variables
    -> Ubuntu WSL2 / Ansible environment setup and verification
    -> Final Terraform plan and HTTP health verification
```

Terraform owns the network and container; Ansible owns the operational manifest and verifies live resources. The manifest does not configure the Flask process. The M4 endpoint is published on loopback by default (host port 5001, container port 5000). Jenkins is not invoked by this workflow.

### Planned integrated workflow

```text
Application source and deployment contract
    -> CI testing and image generation
    -> Registry / deployment automation
    -> Kubernetes workload
    -> Logs, metrics and health information
    -> AI-assisted analysis and recommendations
    -> Validated recovery workflow
```

Infrastructure provisioning supports the deployment environment. Monitoring and AI analysis form a feedback path, not a replacement for deterministic validation or operator oversight. CI, local image generation and operator-initiated local infrastructure automation are implemented in the reference design; registry publishing, integrated monitoring and AI-assisted recovery remain future work.

See [architecture.md](architecture.md) for the detailed topology, control flow and trust boundary.

## 7. AI Component

The AI layer is planned for later milestones. Its proposed responsibilities include collecting relevant failure evidence, classifying failure categories, correlating logs and metrics, suggesting plausible root causes and generating troubleshooting recommendations.

A future onboarding capability may inspect supported application source and configuration to identify language, framework, dependencies, entry point, port and health-check requirements. Generated deployment configuration must be validated before use.

Initial evidence categories include invalid configuration, failed application tests, environment failures and image build failures. M3 includes controlled experiments for the first two categories; consult individual verification records for confirmed outcomes and inferred classifications. It did not implement an AI classifier. AI output should distinguish observed evidence from inferred explanations, avoid exposing secrets and require appropriate validation before remediation. Automatic AI-driven recovery remains future work.

## 8. DevOps Component

The implemented Jenkins job `ai-devops-platform-ci` retrieves the GitHub feature branch using the tracked root `Jenkinsfile`. The controller runs in a custom Linux Jenkins image with Docker CLI and Buildx, a persistent `jenkins_home` volume and access to the Docker host socket.

| Build parameter | Default | Purpose |
|---|---|---|
| TEST_IMAGE | `python:3.13-slim` | Select temporary Python test image |
| IMAGE_NAME | `ai-devops-platform` | Select restricted local image repository name |
| DOCKERFILE_PATH | Actual tracked root filename (`Dockerfile` or `dockerfile`) | Select relative application Dockerfile |
| APP_ENV | `development` | Select temporary test environment |

The root application filename is case-sensitive in the Linux CI workspace. Each repository retains its actual spelling in both the parameter default and environment fallback; neither member needs to rename working source files. The application contract currently expects `app/`, `tests/`, `requirements.txt`, `pytest.ini` and an appropriate application Dockerfile. The application health check uses port 5000. `APP_ENV` affects the test container; the application image retains its Dockerfile runtime defaults.

### CI verification methodology and evidence

| Scenario | Expected outcome |
|---|---|
| Successful baseline | Local versioned Docker image created |
| Intentional test assertion failure | Pipeline fails; packaging skipped |
| Correct test restored | Tests and packaging succeed |
| Default parameters | All five stages succeed |
| Alternative image name and testing environment | Selected image name and test environment used |
| Invalid image name | Configuration validation fails; later stages skipped |
| Valid default parameters restored | Successful build with revision label |

Both members supplied successful final default-parameter builds, passing local pytest results and matching image revision labels. Earlier application runtime checks established endpoint and health-check behavior. M4 reuses a selected, locally available CI image and verifies its runtime health and revision traceability; consult individual evidence for the selected artifact and observed results. Actual build numbers, source revisions, image IDs, test timings, cleanup observations and earlier experimental outcomes are recorded in the respective [verification results](verification-results.md). Inferred experiment classifications must remain clearly identified. One member's evidence does not establish the other's results.

The build artifact is tagged `<IMAGE_NAME>:ci-<BUILD_NUMBER>` and labeled with `org.opencontainers.image.revision`. Compare the label with the checked-out source revision, not automatically with a later documentation-only commit. This establishes source traceability, not bit-for-bit reproducibility.

The supported parameter choices include Python 3.12, but this choice, alternate Dockerfile selection, fresh-job initialization and reuse with another application have not been independently verified. The current workflow is configurable Python CI, not universal application onboarding or automated CD.

See [jenkins-cicd.md](jenkins-cicd.md) for setup and operating instructions.

### M4 infrastructure automation

The `infrastructure/terraform/` configuration declares a dedicated Docker network and application container, using the existing local CI image as a data source. Inputs include the Docker endpoint, image tag, resource names, host port, environment, restart policy and health wait timeout. The provider version is locked. Local variables, state and saved plans must not be committed.

The `infrastructure/ansible/` configuration uses local inventory and two roles: `environment_setup` creates a private JSON operational manifest under the Linux user's home directory; `platform_verify` asserts Docker connectivity, resource identity, labels, image revision, network membership, port bindings, restart policy and HTTP health. Terraform exports 13 outputs, mapped into 14 Ansible variables including the identity-verification flag.

The scripts in `infrastructure/scripts/` export variables (`export-ansible-vars.ps1`), run the playbook (`run-ansible.sh`) and orchestrate deployment (`deploy-platform.ps1`). The unified workflow skips apply when the plan is unchanged, and requires operator approval for planned changes. `-PlanOnly` skips apply and subsequent deployment stages. Review plans carefully: provider refresh may have side effects, as observed in the stopped-container experiment.

| Experiment | Expected verification |
|---|---|
| Repeated deployment | No Terraform changes; no Ansible corrective changes |
| Application outage | HTTP and Ansible detect failure; Terraform recreates missing container |
| Operational manifest drift | Ansible detects difference and restores desired contents |
| Restart policy drift | Ansible detects mismatch; Terraform reconciles in place where supported |
| Dedicated infrastructure teardown | Reviewed destroy plan removes only M4 resources; approved deployment recreates both |
| Post-recovery verification | Healthy endpoints, correct identities and no remaining drift |

Actual results and local evidence belong in each member's verification records. The reference recovery workflow is operator-approved automation, not autonomous AI self-healing. Check mode may report an assertion failure when the role reads a drifted file after predicting a correction. Reproducibility assumes the existing application image and installed tools; it is not a fresh-machine or bit-for-bit reproducibility claim. See [infrastructure-automation.md](infrastructure-automation.md) for the operating procedure.

## 9. Monitoring Component

The reference application exposes `GET /` and `GET /health`. Docker periodically checks `/health` through the application image's HEALTHCHECK definition. Jenkins console output provides CI execution evidence, including checkout revisions, test output, build results and image metadata.

These capabilities establish basic health and build visibility, but are not an integrated monitoring platform. M6 is intended to introduce metrics collection, dashboards, alerts and log collection using suitable components such as Prometheus and Grafana. Operational evidence can then be made available to the planned AI analysis layer.

Future evaluation may measure failure detection time, diagnosis usefulness, recovery verification and the reliability of proposed recommendations. These are proposed evaluation criteria, not measured performance improvements.

## 10. Deployment Strategy

Development and validation use independent Windows hosts with Docker Desktop in Linux container mode. Each member uses the Jenkins host port documented in their [environment profile](environment-profile.md), mapped to container port 8080. The reference application uses port 5000. The custom Jenkins image includes Java 21, Docker CLI and Buildx; the host engine provides BuildKit. Exact installed versions, socket source, repository URL and local paths belong in the individual profile rather than this shared overview.

The present root Jenkins controller and writable Docker socket are suitable only for a trusted academic lab. Restrict access to trusted users, protect the persistent volume and backups, and never run two controllers against the same Jenkins home. The present ports are published on all host interfaces; local-only binding is a recommended fresh-install improvement. Do not expose credentials or `.env` files. Dependency and base image pinning, controller isolation and production security controls remain improvements.

M4 uses a dedicated Terraform-managed bridge network and loopback-only application port binding. Ubuntu WSL2 runs Ansible as a normal Linux user against the same Docker engine. Keep Terraform state, local variables, plans and generated evidence out of Git; keep the dependency lock file and example variables tracked. The operational manifest is stored in the Linux home directory with restricted permissions. Docker access remains privileged; this is a trusted local academic environment, not a production security model.

### Milestone roadmap

| Milestone | Scope | Status |
|---|---|---|
| M0 | Repository and collaboration | Completed |
| M1 | Project foundation and local development | Completed |
| M2 | Docker containerization | Completed |
| M3 | Jenkins CI/CD foundation | Implemented; individual closure evidence recorded separately |
| M4 | Infrastructure automation | Reference implementation available; individual verification and closure tracked separately |
| M5 | Kubernetes deployment | Common technical acceptance passed; individual Git closure tracked separately |
| M6 | Monitoring and observability | Planned |
| M7 | AI-powered DevOps analysis | Planned |
| M8 | Failure simulation and recovery | Planned |
| M9 | Integration and final validation | Planned |

The final demonstration should focus on a supported application's lifecycle from source to validated deployment, monitoring, failure analysis and recovery. Where feasible, a second workload can demonstrate portability. Cloud deployment is optional and depends on project resources and requirements.

### Documentation and collaboration policy

Maintain the same README, architecture, project overview, Jenkins guide, infrastructure automation guide and Kubernetes deployment guide in both repositories. Extend common milestone guides as new components are implemented; preserve individual configurations and observed verification evidence in the two reference files. Use the same technical methodology and record genuine implementation differences explicitly. Each member validates and commits changes independently through their own feature branch and Pull Request workflow.

### Related documentation

- [Main project README](../README.md)
- [Architecture and design](architecture.md)
- [Jenkins CI/CD guide](jenkins-cicd.md)
- [Infrastructure automation guide](infrastructure-automation.md)
- [Kubernetes deployment guide](kubernetes-deployment.md)
- [Authoritative Jenkins Pipeline](../Jenkinsfile)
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
