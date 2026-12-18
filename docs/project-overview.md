# AI DevOps Platform — Project Overview

- **Project type:** Academic final-year project.
- **Group members:** Laxmi Solanki and Upasana Parmar.
- **Shared documentation:** Identical in both independently maintained repositories.
- **Technical baseline:** 14 December 2026; M0–M4 completed; M5 local Kubernetes deployment implemented. Individual validation and closure are tracked separately.

Use the [environment profile](environment-profile.md) for local settings and [verification results](verification-results.md) for individual evidence. The tracked implementation files in each repository are authoritative. These individual reference files are introduced in M3.9.6.

## 1. Project Objective

The objective is to develop a modular AI-assisted DevOps platform that progressively integrates automated testing, application packaging, infrastructure provisioning, deployment, observability and intelligent troubleshooting.

The platform aims to reduce repetitive manual effort involved in building, deploying, monitoring and diagnosing supported applications. The current Flask application is a reference workload for establishing the platform foundation, not the intended final product or a permanent framework restriction.

Specific objectives:

- Establish a version-controlled and reproducible development workflow.
- Automate application testing and Docker image generation through Jenkins.
- Standardize supported application inputs through a deployment contract.
- Implement local infrastructure automation (M4), then introduce Kubernetes deployment (M5).
- Collect operational logs, metrics and health information.
- Explore AI-assisted failure classification, root cause hypotheses and remediation recommendations.
- Evaluate the integrated platform through controlled failure and recovery experiments.

## 2. Problem Statement

Modern applications require frequent changes, testing, deployment and operational maintenance. When a failure occurs, developers often need to inspect multiple tools, identify affected services, correlate logs and metrics, determine possible causes, apply a correction and verify recovery.

Manual workflows may introduce inconsistent configuration, delayed failure detection, unnecessary builds and repeated troubleshooting effort. Different application runtimes and deployment requirements also make a single rigid pipeline difficult to reuse.

This project investigates how standardized application contracts, automated quality gates, containerization, monitoring and AI-assisted analysis can work together to improve the consistency and efficiency of these workflows. It does not assume that every application can be onboarded without configuration or that AI-generated diagnoses are always correct.

## 3. Proposed Solution

The proposed platform separates the application workload from the DevOps infrastructure. GitHub provides version-controlled source; Jenkins validates configuration, tests supported workloads and builds Docker images. M4 introduces local infrastructure provisioning and deployment. M5 introduces local Kubernetes deployment; later milestones introduce monitoring and AI-assisted analysis of operational evidence.

Both members independently implement the entire project using a shared technical design, rather than sharing one running Jenkins controller or Docker image store. The design is local-first and incremental. Each milestone establishes a working baseline before additional components are integrated. Configuration changes should be version-controlled where practical, and automated quality gates should prevent unsuitable changes from advancing.

The M3 pipeline ends at a versioned local Docker image. M4 adds manually initiated local infrastructure deployment through Terraform and Ansible. Jenkins continues to produce the local image; it does not trigger M4 automatically. Registry publishing, integrated monitoring and AI remediation remain future work.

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
| Infrastructure automation | Completed; see individual closure records (M4) |
| Kubernetes deployment | Implemented; individual closure tracked separately (M5) |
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
| Terraform / Ansible | Infrastructure and configuration automation | Implemented (M4) |
| Kubernetes / Kustomize | Local container orchestration and declarative configuration | Implemented (M5) |
| Prometheus / Grafana | Metrics collection and visualization | Planned |
| AI/LLM components | Evidence analysis and troubleshooting assistance | Planned |

FastAPI and other application frameworks are possible future workloads, not required dependencies of the present implementation. AWS is a possible future deployment target, not a requirement of M3.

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

Infrastructure provisioning supports the deployment environment. Monitoring and AI analysis form a feedback path, not a replacement for deterministic validation or operator oversight. CI, local image generation and separately initiated M4/M5 local deployment are implemented; the integrated registry, monitoring and AI feedback workflow remains planned.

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

Both members supplied successful final default-parameter builds, passing local pytest results and matching image revision labels. Earlier application runtime checks established endpoint and health-check behavior. Subsequent runtime verification is recorded in the individual verification results. Actual build numbers, source revisions, image IDs, test timings, cleanup observations and earlier experimental outcomes are recorded in the respective [verification results](verification-results.md). Inferred experiment classifications must remain clearly identified. One member's evidence does not establish the other's results.

The build artifact is tagged `<IMAGE_NAME>:ci-<BUILD_NUMBER>` and labeled with `org.opencontainers.image.revision`. Compare the label with the checked-out source revision, not automatically with a later documentation-only commit. This establishes source traceability, not bit-for-bit reproducibility.

The supported parameter choices include Python 3.12, but this choice, alternate Dockerfile selection, fresh-job initialization and reuse with another application have not been independently verified. The current workflow is configurable Python CI, not universal application onboarding or automated CD.

See [jenkins-cicd.md](jenkins-cicd.md) for setup and operating instructions.

## 9. Monitoring Component

The reference application exposes `GET /` and `GET /health`. Docker periodically checks `/health` through the application image's HEALTHCHECK definition. Jenkins console output provides CI execution evidence, including checkout revisions, test output, build results and image metadata.

These capabilities establish basic health and build visibility, but are not an integrated monitoring platform. M6 is intended to introduce metrics collection, dashboards, alerts and log collection using suitable components such as Prometheus and Grafana. Operational evidence can then be made available to the planned AI analysis layer.

Future evaluation may measure failure detection time, diagnosis usefulness, recovery verification and the reliability of proposed recommendations. These are proposed evaluation criteria, not measured performance improvements.

## 10. Deployment Strategy

Development and validation use independent Windows hosts with Docker Desktop in Linux container mode. Each member uses the Jenkins host port documented in their [environment profile](environment-profile.md), mapped to container port 8080. The reference application uses port 5000. The custom Jenkins image includes Java 21, Docker CLI and Buildx; the host engine provides BuildKit. Exact installed versions, socket source, repository URL and local paths belong in the individual profile rather than this shared overview.

The present root Jenkins controller and writable Docker socket are suitable only for a trusted academic lab. Restrict access to trusted users, protect the persistent volume and backups, and never run two controllers against the same Jenkins home. The present ports are published on all host interfaces; local-only binding is a recommended fresh-install improvement. Do not expose credentials or `.env` files. Dependency and base image pinning, controller isolation and production security controls remain improvements.

### Milestone roadmap

| Milestone | Scope | Status |
|---|---|---|
| M0 | Repository and collaboration | Completed |
| M1 | Project foundation and local development | Completed |
| M2 | Docker containerization | Completed |
| M3 | Jenkins CI/CD foundation | Completed; see individual closure records |
| M4 | Infrastructure automation | Completed; see individual closure records |
| M5 | Kubernetes deployment | Implemented; individual closure tracked separately |
| M6 | Monitoring and observability | Planned |
| M7 | AI-powered DevOps analysis | Planned |
| M8 | Failure simulation and recovery | Planned |
| M9 | Integration and final validation | Planned |

The final demonstration should focus on a supported application's lifecycle from source to validated deployment, monitoring, failure analysis and recovery. Where feasible, a second workload can demonstrate portability. Cloud deployment is optional and depends on project resources and requirements.

### Documentation and collaboration policy

Maintain the same README, architecture, project overview, Jenkins guide, infrastructure automation guide and Kubernetes deployment guide in both repositories after confirming implementation compatibility. Extend common milestone guides as new components are implemented; preserve individual configurations and observed verification evidence in the two reference files. Use the same technical methodology and record genuine implementation differences explicitly. Each member validates and commits changes independently through their own feature branch and Pull Request workflow.

### Related documentation

- [Main project README](../README.md)
- [Architecture and design](architecture.md)
- [Jenkins CI/CD guide](jenkins-cicd.md)
- [Authoritative Jenkins Pipeline](../Jenkinsfile)
- [Individual environment profile](environment-profile.md)
- [Individual verification results](verification-results.md)


## 11. M4 infrastructure automation

M4 adds manually initiated local infrastructure deployment through Terraform and Ansible. Jenkins continues to produce the local image; it does not trigger M4 automatically. The deployment uses a dedicated bridge network, a container selected from an existing local image, configurable environment and host port, and health verification. Ansible runs in non-root Ubuntu under WSL and maintains a private operational JSON file. Dynamic identity checks connect Terraform outputs to actual Docker resources. Controlled failure, recovery and reproducibility are evaluated locally; individual evidence determines which experiments have passed. This is not cloud provisioning, Kubernetes deployment or AI remediation.

See [infrastructure automation](infrastructure-automation.md).

## 12. M5 Kubernetes deployment

M5 deploys an existing local CI image independently of the M4 Terraform-managed container. The reference configuration uses a Namespace, ConfigMap, two-replica Deployment, ClusterIP Service, health probes, resource settings and rolling update strategy. Kustomize separates common manifests from the generated individual image selection. PowerShell automates validation, application and rollout checks; a separate verifier checks live configuration and application connectivity. Controlled experiments evaluate self-healing, manual scaling, invalid-image rollback, probe recovery, declarative convergence, repeatability and missing-image rejection. Consult individual evidence for actual outcomes.

The current scope is a local single-node lab, not registry-backed continuous deployment, production high availability, integrated monitoring or AI-driven recovery. See [Kubernetes deployment guide](kubernetes-deployment.md).
