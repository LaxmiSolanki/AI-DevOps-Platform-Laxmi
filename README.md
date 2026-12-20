# AI DevOps Platform

An AI-powered DevOps platform designed to automate application
deployment, monitoring, failure detection, and intelligent problem
analysis.

The platform is being developed as a final-year project with the
long-term goal of combining **DevOps automation, monitoring, and
AI-assisted troubleshooting** into a single platform.

------------------------------------------------------------------------

**Master documentation:** This root README is the single maintained project-wide README for both repositories. Update it at every milestone. Existing detailed guides under `docs/` remain supporting references, not competing master READMEs. Keep local settings and individual evidence in [environment profile](docs/environment-profile.md) and [verification results](docs/verification-results.md). Tracked source is authoritative.

## 1. Project Overview

Modern applications require continuous development, testing, deployment,
monitoring, and troubleshooting.

When a production application fails, developers and DevOps engineers
normally need to:

1.  Detect the failure.
2.  Identify the affected service.
3.  Inspect logs and metrics.
4.  Determine the possible root cause.
5.  Fix the problem.
6.  Deploy the fix.
7.  Verify that the application has recovered.

The goal of this project is to build a platform that can automate as
much of this process as possible.

The final platform is intended to:

-   Accept and support different types of applications through a
    standardized deployment contract.
-   Automate application build and deployment.
-   Run automated tests.
-   Containerize applications.
-   Deploy applications using Kubernetes.
-   Monitor application health and system metrics.
-   Collect logs and operational information.
-   Detect failures and abnormal behavior.
-   Use AI to analyze detected problems.
-   Provide possible causes and remediation recommendations.
-   Progressively reduce the amount of application-specific DevOps
    configuration required from a developer.

------------------------------------------------------------------------

# 2. Project Vision & Application Strategy

The platform is **not intended to be limited to the current Flask
application**.

The Flask application used during M1 and M2 is a deliberately small
**reference/demo workload**. It provides a stable application on which
the DevOps infrastructure can be developed and verified without allowing
application-development complexity to dominate the project.

The long-term vision is to make the platform as **application-agnostic
as reasonably practical**.

A suitable application should be able to enter the platform through a
standardized interface such as:

``` text
Application Source
       │
       ├── Source code
       ├── Build configuration
       ├── Dependencies
       ├── Environment variables
       ├── Application port
       ├── Health endpoint/check
       └── Deployment requirements
                │
                ▼
        AI-DevOps Platform
```

The platform should therefore be capable of working with different
application technologies, for example:

  Application type               Target support
  ------------------------------ ---------------------------------------
  Flask                          Reference application; simple M9 onboarding
  FastAPI                        Potential final/reference application
  Django                         Planned/general compatibility
  Node.js / Express              Planned/general compatibility
  React or other frontend        Planned/general compatibility
  Java / Spring Boot             Planned/general compatibility
  Go applications                Planned/general compatibility
  .NET applications              Planned/general compatibility
  Static websites                Supported by M9 (root index.html)
  Multi-container applications   Support with additional configuration

> **Important:** "Application-agnostic" does not mean that literally
> every application can be deployed with zero configuration.
> Applications may have different runtimes, dependencies, databases,
> hardware requirements, networking requirements, secrets, or deployment
> architectures. The platform will aim to standardize the common
> deployment workflow while allowing application-specific configuration
> where necessary.

### Current application vs. final showcase application

The project will use the current Flask application as the **initial
reference workload** while the DevOps foundation is established.

Later in the project, the application layer may be enhanced into a more
realistic demonstration application, potentially including:

-   A web dashboard.
-   A REST API.
-   A database.
-   Authentication where appropriate.
-   Application health endpoints.
-   Metrics and operational information.
-   A small AI-related component or integration where it supports the
    project objective.

The final application should remain intentionally small enough that the
main focus of the project remains **DevOps automation, infrastructure,
observability, and AI-assisted troubleshooting**, rather than becoming a
separate large web-development project.

### Flask vs. FastAPI

The current application uses Flask because it is lightweight, mature,
and sufficient for establishing the initial application and DevOps
foundation.

FastAPI is also a suitable option, particularly if the application
evolves toward a more API-centric architecture. It provides modern
API-development features such as request validation and automatic
OpenAPI/Swagger documentation.

The project does **not** need to switch from Flask to FastAPI during M3
merely for framework modernization. A framework change would be
considered later if it provides a clear benefit to the final application
architecture.

The important design principle is:

> **The DevOps platform should not depend on one particular application
> framework.**

The application framework is therefore a replaceable workload-level
decision, while Docker, Jenkins, Terraform, Ansible, Kubernetes,
monitoring, and AI-assisted analysis form the platform-level
architecture.

### Long-term AI-assisted application onboarding

A future enhancement is to allow the platform's AI layer to inspect an
application and identify information such as:

``` text
Detected language
Detected framework
Dependencies
Likely application entry point
Application port
Build requirements
Health-check capability
Containerization requirements
Deployment requirements
```

The AI could then assist in generating or validating deployment
configuration.

M7 implements repository-marker detection. M9 adds deterministic Flask/static detection, simple requirements inspection and configuration generation using a fixed port 8080 and root HTTP probe. General AI-driven inference remains future work.

------------------------------------------------------------------------

# 3. Current Project Status

## Milestone 1 --- Project Foundation & Local Development Environment

**Status: Completed**

### Completed

-   GitHub repository and collaboration setup.
-   Feature-branch development workflow.
-   Basic Flask web application.
-   `/` application endpoint.
-   `/health` health-check endpoint.
-   Python virtual environment.
-   Dependency management using `requirements.txt`.
-   Automated testing using `pytest`.
-   Pytest configuration using `pytest.ini`.
-   Environment-based configuration using `.env`.
-   `.env.example` configuration template.
-   Git protection for `.env` and development files.
-   Initial project documentation.

### Current reference application

``` text
Flask Application
       │
       ├── GET /
       │
       ├── GET /health
       └── GET /metrics (M6)
```

This application is the current reference workload for M1–M6. It is
intentionally simple so that the project can establish the DevOps
pipeline before increasing application complexity.

------------------------------------------------------------------------

## Milestone 2 --- Docker Containerization

**Status: Completed**

### Completed

-   Docker Desktop and Docker Engine verification.
-   Docker fundamentals and container lifecycle understanding.
-   Docker-ready Flask application configuration.
-   `.dockerignore` creation.
-   Dockerfile creation using `python:3.13-slim`.
-   Docker image build and verification.
-   Docker container execution with port mapping.
-   Runtime environment variable override testing.
-   Docker `HEALTHCHECK` configuration using `/health`.
-   Container failure and recovery testing.
-   Git feature branch, commit, push, Pull Request, and merge workflow.
-   Final Docker and Git verification on `main`.

### M2 Docker flow

``` text
Flask Application
       │
       ▼
   Dockerfile
       │
       ▼
Docker Image
ai-devops-platform:m2.10
       │
       ▼
Docker Container
ai-devops-platform-m2
       │
       ├── Host port 5000 → Container port 5000
       │
       ├── GET /
       │
       └── GET /health
                │
                ▼
        Docker HEALTHCHECK
```

### M2 verification result

``` text
Container: running
Health:     healthy
GET /:      HTTP 200
GET /health: HTTP 200
Git:        main synchronized and clean
```

------------------------------------------------------------------------

## Milestone 3 --- Jenkins CI/CD

**Status: Completed.**

- Containerized Jenkins with Docker CLI and Buildx, persistent `jenkins_home` volume and host Docker socket access.
- GitHub Pipeline job using the version-controlled `Jenkinsfile`.
- Isolated Python/pytest testing, cleanup and failure propagation.
- Buildx image generation with `ci-<build-number>` tags and Git revision labels.
- Parameterized execution with configuration validation and controlled recovery experiments.

Both implementations have successful default-parameter builds with all five stages passing and one passing health test. Actual build numbers, revision labels and timings belong in [verification results](docs/verification-results.md).

See [Jenkins CI/CD guide](docs/jenkins-cicd.md) for setup, commands, final Pipeline code and experimental evidence.

## Milestone 4 --- Infrastructure Automation

**Status: Completed by both members (19 December 2026).**

- Terraform provisions a dedicated Docker bridge network and application container using an existing local CI image.
- Ansible runs under Ubuntu WSL2, generates a private operational manifest and verifies the live Docker resources and HTTP endpoints.
- PowerShell and Bash integrate Terraform outputs with Ansible and provide an operator-initiated deployment workflow.
- Reviewed plans and operator approval govern infrastructure changes. Controlled outage, configuration drift, infrastructure drift and reproducibility experiments form the recovery verification procedure.

See [Infrastructure automation guide](docs/infrastructure-automation.md) for setup, verification, recovery and limitations. Actual results are recorded separately for each member.

------------------------------------------------------------------------

## Milestone 5 --- Kubernetes Deployment

**Status: Completed by both members (19 December 2026).**

- Docker Desktop Kubernetes hosts the reference workload in namespace `ai-devops` using Kustomize, a Deployment and a ClusterIP Service.
- ConfigMaps and a locally managed Opaque Secret supply configuration; startup, readiness and liveness probes use `/health`.
- Manual scaling, native self-healing, rolling updates, rollback and controlled failure experiments form the verification procedure.
- PowerShell scripts validate, deploy and verify the selected existing local CI image. The default image is resolved from Terraform outputs; M4 resources remain separate.
- Namespace recreation and repeated deployment test reproducibility and idempotency. Individual results and closure are recorded separately.

The reconciled baseline uses two replicas, 3-second HTTP probe timeouts, CPU requests/limits of 100m/250m and memory requests/limits of 64Mi/128Mi per container. Service account token mounting and privilege escalation are disabled; all Linux capabilities are dropped and seccomp uses RuntimeDefault. The common verifier executes 88 checks with host access enabled for the accepted two-replica explicit-image baseline. Both members have passed this runtime baseline; formal Git closure was subsequently completed by both members.

See [Kubernetes deployment guide](docs/kubernetes-deployment.md).

------------------------------------------------------------------------

## Milestone 6 --- Monitoring, Observability & Centralized Logging

**Status: Completed by both members (20 December 2026).**

- Flask Prometheus instrumentation and structured JSON request logs.
- Prometheus application discovery, cAdvisor and kube-state-metrics; eight Grafana dashboard panels.
- Three alert rules, verified firing and recovery experiments.
- Loki and Grafana Alloy centralized logs, Grafana datasource provisioning.
- Eleven automated tests passed locally and in Jenkins; deployed images verified.
- Both members completed M6 runtime verification and Git closure.

## Milestone 7 --- AI-Powered DevOps Analysis

**Status: Implemented; completion is assessed per member using the verification criteria below.**

- Read-only Prometheus, Loki and Kubernetes collectors.
- Deterministic anomaly detection, possible causes and advisory recommendations.
- Optional Gemini cloud analysis with allowlisted aggregate evidence and local fallback.
- Repository-marker application detection, CLI and JSON reports.
- Acceptance baseline: 38 automated tests, live local and Gemini analysis, and missing-key fallback.
- Real failure/recovery experiments remain M8 work. Individual evidence is kept separately.

## Milestone 8 --- Controlled Failure and Recovery

**Status: Implemented; individual runtime, CI and Git acceptance recorded separately.**

Host-side `recovery_engine` implements approved F01 outage and F02 invalid-image experiments, before/during/after evidence, guarded restoration and interrupted-run recovery. F03 live mismatch injection and F04 live HTTP 5xx injection/recovery remain deferred. See [M8 operations](docs/m8-recovery.md).

## Milestone 9 --- Automated Deployment and Centralized Dashboard

**Status: Implemented; individual acceptance requires live verification, Jenkins and Git closure.**

- Local browser dashboard with live logs, persistent run history, copy controls and generated evidence.
- Trusted public GitHub simple Flask or static HTML onboarding; built-in static demo.
- Deterministic Dockerfile, build-template Jenkinsfile and Kubernetes manifest generation; optional Gemini advisory analysis.
- Direct local Docker build, isolated Kubernetes namespace, server dry-run, rollout and HTTP verification.
- Reference M6–M8 observability and approved F01/F02 recovery; direct inspection of newly onboarded workloads.
- Current regression baseline: 59 tests. See [M9 operations](docs/m9-dashboard.md).

# 4. Project Architecture

The final project is planned to evolve toward an application-agnostic
architecture in which the current Flask application is one reference
workload rather than the platform's permanent limitation:

``` text
                    Developer
                        │
                        ▼
             Application Source / GitHub
                        │
                        ▼
                AI-Assisted Analysis
                        │
            ┌───────────┼───────────┐
            ▼           ▼           ▼
        Language     Framework    Dependencies
        Detection    Detection     / Config
            │           │           │
            └───────────┼───────────┘
                        ▼
                Deployment Contract
                        │
                        ▼
                     Jenkins
                        │
          ┌─────────────┼─────────────┐
          │             │             │
          ▼             ▼             ▼
       Testing        Build      Quality/Security
          │             │             │
          └─────────────┼─────────────┘
                        ▼
                  Docker Image
                        │
                        ▼
                Registry / Artifact
                        │
                        ▼
                  Kubernetes
                        │
                 ┌──────┴──────┐
                 │             │
                 ▼             ▼
           Application     Monitoring
                 │             │
                 │       ┌─────┴─────┐
                 │       │           │
                 │       ▼           ▼
                 │   Prometheus   Grafana
                 │
                 ▼
                Logs
                 │
                 ▼
             AI Analysis
                 │
        ┌────────┼─────────┐
        ▼        ▼         ▼
     Failure   Root Cause  Recommended
     Detection  Analysis    Actions
```

The platform-level pipeline should be reusable across different
supported application workloads.

> **Note:** The diagram above describes the target architecture. M1–M9 form the local reference implementation, including operator-initiated local infrastructure automation, M6 monitoring and M7 read-only AI analysis. Registry publishing, Jenkins-triggered deployment and autonomous AI remediation remain unimplemented; M9 deploys directly using Docker and kubectl.

## Implemented M3 CI architecture

```text
GitHub source + build parameters
    -> Checkout
    -> Validate Configuration
    -> Verify Environment
    -> Automated Tests (temporary Python container)
    -> Build Docker Image (Buildx, local Docker Engine)
    -> Versioned local image + Git revision label
```

Invalid configuration or failed tests stop subsequent stages. The test container is cleaned up on normal completion or test failure. Jenkins records the result and console logs. See [architecture](docs/architecture.md) for the component design.

## Implemented M4 infrastructure architecture

```text
Existing local Jenkins CI image + local Terraform variables
    -> deploy-platform.ps1 (operator initiated)
    -> Terraform init, validate, plan and approved apply when needed
    -> Dedicated Docker network and application container
    -> export-ansible-vars.ps1 (14 variables from 13 Terraform outputs)
    -> run-ansible.sh (Ubuntu WSL2)
    -> Ansible environment_setup and platform_verify roles
    -> Final Terraform consistency and HTTP health checks
```

Terraform owns the container and network; Ansible owns the operational manifest and verifies the deployed infrastructure. The manifest does not change Flask runtime configuration. Jenkins is not invoked by this deployment workflow.

------------------------------------------------------------------------

## Implemented M5 Kubernetes architecture

```text
Existing local CI image (Terraform outputs or explicit tag)
    -> PowerShell validation and Kustomize public manifests
    -> Namespace + ConfigMap + protected local Secret
    -> Deployment -> ReplicaSet -> Pods (port 5000)
    -> ClusterIP Service -> local port-forward (5002)
    -> Automated verification of health, identity and configuration
```

M4 Terraform/Ansible resources remain independent. Jenkins is not automatically invoked. Native Kubernetes recovery is not AI-driven remediation. No registry, HPA or production availability guarantee is implemented. M6 adds monitoring. Reproducibility covers an existing local cluster with retained prerequisites, not a fresh machine.

## Implemented M6 observability architecture

```text
Flask Pods (ai-devops) -> /metrics -> Prometheus -> Grafana
Kubernetes API / cAdvisor / kube-state-metrics -> Prometheus
Flask stdout JSON -> Alloy (Kubernetes pod log API) -> Loki -> Grafana Explore
Prometheus -> alert rules (no Alertmanager)
```

Monitoring runs in namespace `monitoring`; M4 remains independent. Grafana, Prometheus and Loki storage is ephemeral. M7 consumes this monitoring data for read-only diagnosis; autonomous remediation is not implemented.

## Implemented M7 analysis architecture

```text
Prometheus + Loki + Kubernetes API
    -> kubectl service proxy / read-only collectors
    -> deterministic findings and observed health
    -> optional allowlisted aggregate payload -> Gemini REST API
    -> validated advisory response or local fallback
    -> CLI + JSON report (with repository-marker detection)
```

The engine runs on the host, not inside the application image. Jenkins runs isolated automated tests without cloud credentials or cluster access.

## Implemented M8–M9 architecture

```text
Browser (127.0.0.1:8090) -> single dashboard worker
  -> trusted GitHub source / built-in static demo
  -> deterministic detection -> optional Gemini advice
  -> Dockerfile + Jenkins build template + Kubernetes manifest
  -> Docker build -> isolated namespace -> dry-run -> apply
  -> rollout -> HTTP verification -> run history and evidence
  -> reference observation: M7 collectors -> Prometheus / Loki / Kubernetes
  -> approved reference recovery: M8 journal -> F01/F02 -> restore -> verify
```

Existing Jenkins CI tests the platform itself. The generated Jenkinsfile is not executed by the dashboard. M4 remains independent; new workloads are inspected directly, not automatically enrolled in reference monitoring.

# 5. Technology Stack

The project will progressively use the following technologies.

  ---------------------------------------------------------------------
  Technology                         Purpose
  ---------------------------------- ----------------------------------
  Python                             Application and automation
                                     development

  Flask                              Current lightweight reference
                                     application

  FastAPI                            Possible later API-oriented
                                     application framework

  pytest                             Automated testing

  Git                                Version control

  GitHub                             Source-code hosting and
                                     collaboration

  Docker                             Standardized application
                                     containerization

  Jenkins                            Implemented CI; M4 and M5 reuse local images

  Kubernetes / Kustomize             M5 local container orchestration

  Prometheus                         Metrics collection and monitoring

  Grafana                            Monitoring dashboards and
                                     visualization

  AI/LLM                             Application analysis, failure
                                     analysis, and intelligent
                                     recommendations

  Ansible                            M4 operational configuration and
                                     platform verification

  Terraform                          M4 local infrastructure provisioning

  PowerShell / Bash / Ubuntu WSL2     M4 deployment orchestration and
                                     Linux control environment
  ---------------------------------------------------------------------

Loki stores centralized logs; Grafana Alloy collects application pod logs; kube-state-metrics exposes Kubernetes object state; prometheus-client instruments Flask. These are implemented in M6. M7 uses Python standard-library HTTP requests and the Gemini API (default model `gemini-3.1-flash-lite`); no additional Python dependency or local LLM is required.

------------------------------------------------------------------------

# 6. Project Structure

Current project structure:

``` text
project-root/
│
├── app/
│   ├── __init__.py
│   ├── logging_config.py
│   └── main.py
│
├── tests/
│   ├── test_health.py
│   ├── test_metrics.py
│   ├── test_logging.py
│   ├── test_ai_analysis.py
│   ├── test_ai_cli.py
│   ├── test_ai_resilience.py
│   ├── test_m8_recovery.py
│   └── test_m9_dashboard.py
│
├── ai_engine/
│   ├── __init__.py
│   ├── config.py
│   ├── models.py
│   ├── collectors/ (__init__, base, prometheus, loki, kubernetes)
│   ├── detector.py
│   ├── sanitizer.py
│   ├── prompts.py
│   ├── llm_provider.py
│   ├── analyzer.py
│   ├── application_detector.py
│   ├── reporter.py
│   └── cli.py
│
├── recovery_engine/ (M8 guarded recovery)
├── m9_dashboard/ (engine.py, server.py, index.html, __init__.py)
├── config/
│   └── .gitkeep
│
├── docs/
│   ├── architecture.md
│   ├── project-overview.md
│   ├── jenkins-cicd.md
│   ├── kubernetes-deployment.md
│   ├── infrastructure-automation.md
│   ├── environment-profile.md
│   ├── m8-recovery.md
│   ├── m9-dashboard.md
│   └── verification-results.md
│
├── jenkins/
│   └── Dockerfile
│
├── infrastructure/
│   ├── terraform/ (HCL, example variables, provider lock)
│   ├── ansible/ (inventory, configuration, playbooks, roles)
│   └── scripts/ (PowerShell and Bash automation)
│
├── kubernetes/
│   ├── base/
│   ├── overlays/local/
│   ├── examples/
│   └── scripts/
│
├── monitoring/
│   ├── prometheus/stack.yaml
│   ├── grafana/stack.yaml
│   └── logging/ (stack.yaml, grafana-datasource-patch.json)
├── Jenkinsfile
├── .dockerignore
├── .env.example
├── .gitignore
├── Dockerfile (or dockerfile, as tracked)
├── README.md
├── pytest.ini
└── requirements.txt
```

> Local-only files such as `venv/` or `.venv/` and `.env` exist during development
> but are intentionally not part of the tracked project structure.

### Directory and file purposes

#### `ai_engine/`

Host-side read-only analysis package: collectors obtain monitoring evidence, detector evaluates rules, sanitizer and prompts prepare bounded cloud input, provider validates Gemini responses, analyzer coordinates modes, and CLI/reporter expose results. Application detection uses repository markers. Local `evidence/` and `reports/` are ignored.

#### `app/`

Contains the application source code.

#### `app/main.py`

Contains the Flask application and its endpoints.

#### `app/__init__.py`

Marks the `app` directory as a Python package.

#### `tests/`

Contains automated application tests.

#### `tests/test_health.py`

Tests the `/health` endpoint.

#### `config/`

Reserved for application/configuration-related files that will be
introduced as the project grows.

#### `docs/`

Contains project documentation and architecture information, including the [Jenkins guide](docs/jenkins-cicd.md), [project overview](docs/project-overview.md), [architecture](docs/architecture.md), [environment profile](docs/environment-profile.md) and [verification results](docs/verification-results.md). The last two files contain individual records; the [infrastructure automation guide](docs/infrastructure-automation.md) and other common documents are shared.

#### `infrastructure/`

Contains Terraform definitions, Ansible roles and integration scripts. Local `terraform.tfvars`, state, plans, provider cache and generated evidence are Git ignored. The provider lock and example variables are tracked.

#### `kubernetes/`

Common manifests, local overlay, example Secret and deployment/verification scripts. Generated `overlays/local-runtime/` and `evidence/` remain Git ignored. See [M5 guide](docs/kubernetes-deployment.md).

#### `.env.example`

Example environment configuration that can safely be committed to
GitHub.

#### `.env`

Local environment configuration.

This file must **not** be committed to GitHub.

#### `.gitignore`

Specifies files and directories that Git should ignore.

#### `pytest.ini`

Contains pytest configuration, including the test directory and Python
import path.

#### `requirements.txt`

Contains Python dependencies required by the project.

#### Application `Dockerfile` or `dockerfile`

Defines how the Flask application is packaged into a Docker image. The
current Dockerfile uses Python 3.13 slim, installs dependencies from
`requirements.txt`, copies the application, configures `APP_ENV` and
`APP_PORT`, exposes port `5000`, defines a Docker `HEALTHCHECK`, and
starts the application with `python -m app.main`.

#### `Jenkinsfile`

Declarative Pipeline with controlled parameters, validation, testing and local Docker image builds.

#### `jenkins/Dockerfile`

Custom Jenkins image definition with Java 21 base image, Docker CLI and Buildx. The application filename may be `Dockerfile` or `dockerfile` depending on the repository; the Jenkins file is `jenkins/Dockerfile`. Linux paths are case-sensitive. Use the actual tracked spelling.

#### `.dockerignore`

Controls which local files are excluded from the Docker build context.
It excludes the virtual environment, `.env`, Git metadata, Python cache
files, editor configuration, and log files.

------------------------------------------------------------------------

# 7.  Deployment Environment Strategy

The platform will be developed and validated **locally first**.

M3 uses Jenkins in a Linux container on Docker Desktop, with web access at the host port recorded in the environment profile, persistent storage and access to the host Docker Engine. The active environment runs Jenkins as root with the Docker socket mounted; restrict access to trusted users in this academic lab.

M4 uses the same local Docker engine through Windows PowerShell and Ubuntu WSL2. Its default endpoint is `http://127.0.0.1:5001` (container port 5000), separate from previous milestone containers.

M5 uses the Docker Desktop Kubernetes context, a ClusterIP Service and loopback port-forward on port 5002. M4 remains on its configured host port.

The local environment is the primary development and testing environment
and may progressively include:

-   Docker
-   Jenkins
-   Kubernetes
-   Prometheus
-   Grafana
-   AI/LLM components
-   Terraform
-   Ansible

The architecture will also be designed to support deployment to a cloud
environment when required.

**AWS may be used as a cloud deployment target for the final
demonstration**, subject to project resources, time, and account
availability.

The platform should remain as **cloud-agnostic as reasonably
practical**. AWS is therefore considered a deployment target rather than
a hard dependency of the platform.

The intended deployment model is:

``` text
                    AI-DevOps Platform
                           │
              ┌────────────┴────────────┐
              │                         │
              ▼                         ▼
       Local Environment          Cloud Environment
              │                         │
         Kubernetes              AWS / Kubernetes
              │                         │
              └────────────┬────────────┘
                           ▼
                    Same Application
                    & DevOps Workflow
```

The project will not require AWS for every milestone. Local development
and validation will remain possible throughout the project.

This separates the project into three logical layers:

``` text
Application
    │
    ├── Flask / FastAPI / Node.js / etc.
    │
    ▼
DevOps Platform
    │
    ├── GitHub
    ├── Jenkins
    ├── Docker
    ├── Terraform
    ├── Ansible
    ├── Kubernetes
    ├── Monitoring
    └── AI
    │
    ▼
Deployment Environment
    │
    ├── Local
    └── Cloud (potentially AWS)
```

The platform-level automation should remain reusable across these
deployment environments wherever practical.

# 8. Prerequisites

For the M1–M3 development environment, install:

-   Python 3.13
-   Git
-   Visual Studio Code
-   A GitHub account with access to the project repository
-   Docker Desktop with Linux containers enabled

For M3, build the custom Jenkins image from `jenkins/Dockerfile` and follow the [Jenkins setup guide](docs/jenkins-cicd.md). Docker Desktop must use Linux containers; Java is included in the Jenkins base image.

For M4, install Terraform (`>= 1.6.0, < 2.0.0`), use the locked Docker provider 3.6.2, and configure Ubuntu WSL2 with Docker Desktop integration, a normal Linux user, Python 3 and isolated Ansible installation (reference: ansible-core 2.20.12). A verified local CI image is required. See the [M4 prerequisites](docs/infrastructure-automation.md) for the full setup and offline provider option.

For M5, enable Docker Desktop Kubernetes (single-node kubeadm), verify `kubectl`, use Windows PowerShell 5.1 and retain a verified local Linux image. See the [M5 guide](docs/kubernetes-deployment.md).

M6 requires the existing M5 cluster, an instrumented local CI image, and the monitoring images described in section 17. M7 requires the active Python environment and working kubectl access to the M6 cluster for live analysis. Gemini access and internet connectivity are optional for cloud mode only.

------------------------------------------------------------------------

# 9. Clone the Repository

Clone the appropriate project repository:

``` bash
git clone <repository-url>
```

Move into the project directory:

``` bash
cd <project-folder>
```

Verify that Git is working:

``` bash
git status
```

------------------------------------------------------------------------

# 10. Python Virtual Environment

The project uses a Python virtual environment so that project
dependencies remain isolated from the global Python installation.

## Create the virtual environment

From the project root:

### Windows PowerShell

``` powershell
if (-not (Test-Path .\venv\Scripts\Activate.ps1) -and -not (Test-Path .\.venv\Scripts\Activate.ps1)) {
    python -m venv venv
}
```

For a fresh environment this creates `venv/` inside the project directory. Existing environments are preserved; do not recreate them unnecessarily.

------------------------------------------------------------------------

# 11. Activate the Virtual Environment

For Windows PowerShell:

``` powershell
if (Test-Path .\.venv\Scripts\Activate.ps1) {
    . .\.venv\Scripts\Activate.ps1
} elseif (Test-Path .\venv\Scripts\Activate.ps1) {
    . .\venv\Scripts\Activate.ps1
} else {
    throw 'Virtual environment not found; follow section 10 first.'
}
```

After successful activation, the terminal should show `(venv)` or `(.venv)`. For example:

``` text
(venv) PS D:\Project\AI-DevOps-Platform>
```

------------------------------------------------------------------------

# 12. Verify the Python Environment

After activating the virtual environment, verify which Python executable
is being used:

``` powershell
python -c "import sys; print(sys.executable)"
```

The output should point to the project's virtual environment:

``` text
...\project-root\venv\Scripts\python.exe
(or ...\project-root\.venv\Scripts\python.exe)
```

This verification is important because installing packages with the
wrong Python environment can cause dependency and import errors.

------------------------------------------------------------------------

# 13. Install Dependencies

With the virtual environment activated:

``` powershell
python -m pip install -r requirements.txt
```

Using:

``` text
python -m pip
```

is preferred because it ensures that pip is associated with the
currently selected Python interpreter.

To verify installed dependencies:

``` powershell
python -m pip list
```

------------------------------------------------------------------------

# 14. Environment Configuration

The application uses environment variables for configuration.

## `.env.example`

The repository contains:

``` text
APP_ENV=development
APP_PORT=5000
```

This file acts as a template for developers.

## Create `.env`

Create a `.env` file in the project root:

``` text
APP_ENV=development
APP_PORT=5000
```

The `.env` file is intended for local configuration and must not be
committed to Git.

The `.gitignore` file contains:

``` text
.env
```

to prevent accidental commits.

------------------------------------------------------------------------

# 15. Run the Application

Make sure the virtual environment is active.

Run:

``` powershell
python -m app.main
```

The application should start on:

``` text
http://127.0.0.1:5000
```

------------------------------------------------------------------------

# 16. Application Endpoints

## Home Endpoint

### Request

``` text
GET /
```

URL:

``` text
http://127.0.0.1:5000/
```

Expected response:

``` text
AI DevOps Platform is running
```

------------------------------------------------------------------------

## Health Endpoint

### Request

``` text
GET /health
```

URL:

``` text
http://127.0.0.1:5000/health
```

Expected response:

``` json
{
    "status": "healthy",
    "environment": "development"
}
```

The health endpoint will become important in later milestones because it
can be used by deployment and orchestration systems to determine whether
the application is healthy.

------------------------------------------------------------------------

## Metrics endpoint (M6)

`GET /metrics` exposes Prometheus text-format metrics. Keep access local or internal.

# 17. Docker Containerization

Milestone 2 adds Docker support so the Flask application can be built
and run as a reproducible container.

## Application Dockerfile (`Dockerfile` or `dockerfile`)

The current application Dockerfile is:

``` dockerfile
FROM python:3.13-slim

WORKDIR /app

COPY requirements.txt .

RUN pip install --no-cache-dir -r requirements.txt

COPY app ./app

ENV APP_ENV=development
ENV APP_PORT=5000

EXPOSE 5000

HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:5000/health', timeout=3)"

CMD ["python", "-m", "app.main"]
```

### Dockerfile responsibilities

-   Uses Python 3.13 slim as the base image.
-   Sets `/app` as the working directory.
-   Installs dependencies from `requirements.txt`.
-   Copies the application source into the image.
-   Provides default `APP_ENV=development`.
-   Provides default `APP_PORT=5000`.
-   Exposes container port `5000`.
-   Uses `/health` as the Docker health-check target.
-   Starts the Flask application with `python -m app.main`.

## `.dockerignore`

The Docker build context excludes:

``` text
venv/
.venv/
.env
.git/
.github/
__pycache__/
**/__pycache__/
.pytest_cache/
**/.pytest_cache/
*.pyc
*.pyo
*.pyd
.vscode/
*.log
infrastructure/
kubernetes/
```

This keeps local development artifacts, Git metadata, environment
secrets, and cache files out of the Docker build context.

## Build the Docker image

For a new M2 build only, from the project root (do not overwrite a preserved milestone tag during documentation work):

``` powershell
$DockerfilePath = @(git ls-files | Where-Object { $_ -ceq 'Dockerfile' -or $_ -ceq 'dockerfile' })
if ($DockerfilePath.Count -ne 1) { throw 'Expected exactly one tracked root application Dockerfile.' }
docker build -f $DockerfilePath[0] -t ai-devops-platform:m2.10 .
```

The M2 implementation was successfully built and verified using the
image tag:

``` text
ai-devops-platform:m2.10
```

## Run the container

``` powershell
docker run --name ai-devops-platform-m2 -p 5000:5000 ai-devops-platform:m2.10
```

The application is exposed through:

``` text
http://localhost:5000
```

The host port `5000` is mapped to container port `5000`.

## Verify the container

``` powershell
docker ps --filter "name=ai-devops-platform-m2"
```

Expected state:

``` text
Up ... (healthy)
```

## Verify the application

``` powershell
(Invoke-WebRequest http://localhost:5000/).StatusCode
```

Expected:

``` text
200
```

``` powershell
(Invoke-WebRequest http://localhost:5000/).Content
```

Expected:

``` text
AI DevOps Platform is running
```

For the health endpoint:

``` powershell
(Invoke-WebRequest http://localhost:5000/health).StatusCode
```

Expected:

``` text
200
```

``` powershell
(Invoke-WebRequest http://localhost:5000/health).Content
```

Expected:

``` json
{"environment":"development","status":"healthy"}
```

## Runtime environment configuration

The container supports runtime environment overrides.

Example:

``` powershell
docker run --name ai-devops-platform-m2-env -p 5001:5000 -e APP_ENV=container-test ai-devops-platform:m2.10
```

This allows the container environment to override the default `APP_ENV`
without changing application source code.

## Docker HEALTHCHECK

The Dockerfile defines:

``` dockerfile
HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 CMD python -c "import urllib.request; urllib.request.urlopen('http://localhost:5000/health', timeout=3)"
```

Docker periodically requests the application's `/health` endpoint from
inside the container.

A successful check produces:

``` text
Health=healthy
```

The final M2 verification showed repeated health-check results with
`ExitCode=0` and:

``` text
FailingStreak=0
Status=healthy
```

## Failure and recovery testing

M2 also tested the container failure/recovery lifecycle.

The application/container was intentionally stopped and Docker reported:

``` text
exited | Health=unhealthy | ExitCode=137
```

The existing container was then started again:

``` powershell
docker start ai-devops-platform-m2
```

After recovery, the final state was:

``` text
running | Health=healthy | ExitCode=0
```

Both application endpoints returned HTTP `200` after recovery.

> **Important:** Docker `HEALTHCHECK` detects and reports health; it
> does not by itself provide the full orchestration and recovery
> behavior that will later be handled by Kubernetes.

## Jenkins CI build (M3)

Use the Jenkins host port recorded in your [environment profile](docs/environment-profile.md). To open the existing job from PowerShell:

```powershell
$JenkinsPort = Read-Host 'Enter your Jenkins host port'
Start-Process "http://localhost:$JenkinsPort/job/ai-devops-platform-ci/"
```

Select **Build with Parameters** when a build is required. The defaults are:

| Parameter | Default |
|---|---|
| TEST_IMAGE | `python:3.13-slim` |
| IMAGE_NAME | `ai-devops-platform` |
| DOCKERFILE_PATH | Actual tracked root filename (`Dockerfile` or `dockerfile`) |
| APP_ENV | `development` |

The `python:3.12-slim` test-image choice has not yet been independently verified. The test environment parameter affects the temporary testing container, not the packaged application's default environment. The Dockerfile remains responsible for the runtime configuration.

After a successful build, check the actual image tag printed in the console:

```powershell
$ImageTag = Read-Host 'Enter the exact successful image tag from Jenkins'
docker image inspect $ImageTag --format "{{json .Config.Labels}}"
git rev-parse HEAD
```

Compare the image revision with the commit checked out by Jenkins (which should match local HEAD when building the same revision). Full setup and usage are in [the Jenkins guide](docs/jenkins-cicd.md).

## Local infrastructure automation (M4)

From the repository root in Windows PowerShell, create the local variables file only if it does not already exist:

```powershell
if (-not (Test-Path infrastructure/terraform/terraform.tfvars)) {
    Copy-Item infrastructure/terraform/terraform.tfvars.example infrastructure/terraform/terraform.tfvars
}
code infrastructure/terraform/terraform.tfvars
```

Set the Docker endpoint and the verified local image tag; review the remaining defaults. Do not commit this file. Configure Ubuntu WSL2 and Ansible as described in the [M4 guide](docs/infrastructure-automation.md). If provider downloads are unavailable, initialize using the verified local provider mirror and matching lock file before running the script.

```powershell
& ".\infrastructure\scripts\deploy-platform.ps1" -WslDistribution Ubuntu -PlanOnly
```

Review the plan. Plan-only mode skips apply, but provider refresh can have side effects; do not treat it as an unconditional read-only guarantee. To deploy:

```powershell
& ".\infrastructure\scripts\deploy-platform.ps1" -WslDistribution Ubuntu
"Deployment exit code: $LASTEXITCODE"
```

Replace `Ubuntu` with the configured WSL distribution if needed. Review all proposed resource changes and type `APPLY` only if they are intended. A no-change plan skips apply. The script exports the current identities, runs Ansible and verifies final consistency and HTTP health.

```powershell
terraform "-chdir=infrastructure/terraform" state list
terraform "-chdir=infrastructure/terraform" plan -detailed-exitcode
"Terraform plan exit code: $LASTEXITCODE"
Invoke-RestMethod http://127.0.0.1:5001/health
Get-Content infrastructure/evidence/m4-ansible-automation.log -Tail 5
python -m pytest -q
```

Use the configured host port if different from 5001. Expected steady-state results: Terraform plan exit code 0, Ansible `ok=38 changed=0 failed=0`, healthy HTTP response with the configured environment and a passing regression test. For controlled recovery experiments, consult the dedicated guide; do not run unrestricted destruction or Docker pruning.

## Local Kubernetes deployment (M5)

From the repository root, with Docker Desktop Kubernetes ready, run the reviewed scripts in child Windows PowerShell processes. The default image is resolved from M4 Terraform outputs; alternatively set `$ImageTag` to a verified full local CI image reference and pass `-ImageTag $ImageTag` consistently to all three invocations.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\kubernetes\scripts\deploy-kubernetes.ps1 -ValidateOnly
if ($LASTEXITCODE -ne 0) { throw 'Validation failed' }
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\kubernetes\scripts\deploy-kubernetes.ps1
if ($LASTEXITCODE -ne 0) { throw 'Deployment failed' }
```

Wait for exactly two ready nonterminating Pods and matching ready endpoints. In a separate terminal, with port 5002 free:

```powershell
kubectl --context=docker-desktop -n ai-devops port-forward --address=127.0.0.1 service/ai-devops-platform-service 5002:5000
```

In the original terminal:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\kubernetes\scripts\verify-kubernetes.ps1 -CheckLocalAccess -LocalPort 5002
if ($LASTEXITCODE -ne 0) { throw 'Verification failed' }
```

Expected: 88/88 for the accepted explicit-image baseline (83 without host checks); counts may depend on image resolution and replica count. Require actual exit 0. Check `http://127.0.0.1:5002/health` for healthy development JSON. Stop your own port-forward with Ctrl+C. Never apply the placeholder image or example Secret directly or print rendered Secret manifests. See the [M5 guide](docs/kubernetes-deployment.md).

## M6 monitoring installation and operation

### Prerequisites

- Docker Desktop with Kubernetes enabled.
- Existing M5 Kubernetes application deployment.
- M6 instrumented application image deployed.
- Required monitoring container images available locally.
- Kubernetes context: docker-desktop.

### Installation

Apply the Prometheus stack first to create the monitoring namespace.

    kubectl --context docker-desktop apply -f monitoring/prometheus/stack.yaml

Provision the grafana-admin Secret in the monitoring namespace
with key password locally before applying Grafana.
Never commit passwords, tokens or encoded Secret values.

    kubectl --context docker-desktop apply -f monitoring/logging/stack.yaml
    kubectl --context docker-desktop apply -f monitoring/grafana/stack.yaml

Prometheus and Grafana use locally available images with
imagePullPolicy Never. Loki and Alloy use versioned images.

Grafana provisions both Prometheus and Loki datasources
and the M6 monitoring dashboard.

The datasource patch JSON is retained as a recovery reference.
It is not required for a fresh installation.

Existing Grafana pods require replacement to reload subPath
provisioning files. Pod replacement loses ephemeral database state.

### Environment-specific Alloy configuration

The common manifest uses the resource profile verified on
Laxmi's laptop.

For environments requiring additional CPU allowance and
relaxed readiness probes, use the following optional override
in PowerShell.

This profile was verified on Upasana's laptop.

    $Patch = @{
        spec = @{
            template = @{
                spec = @{
                    containers = @(
                        @{
                            name = 'alloy'
                            resources = @{
                                requests = @{
                                    cpu = '100m'
                                    memory = '64Mi'
                                }
                                limits = @{
                                    cpu = '1000m'
                                    memory = '128Mi'
                                }
                            }
                            readinessProbe = @{
                                initialDelaySeconds = 15
                                timeoutSeconds = 5
                                periodSeconds = 10
                                failureThreshold = 6
                            }
                        }
                    )
                }
            }
        }
    }

    $PatchFile = Join-Path $env:TEMP 'm6-alloy-profile.json'
    $Patch | ConvertTo-Json -Depth 15 |
        Set-Content -LiteralPath $PatchFile -Encoding ASCII

    kubectl --context docker-desktop -n monitoring patch deployment alloy --type=strategic --patch-file $PatchFile

    Remove-Item -LiteralPath $PatchFile

    kubectl --context docker-desktop -n monitoring rollout status deployment/alloy --timeout=300s

Apply this override only when required.
Reapplying the common manifest may reset these settings.

### Verification

    kubectl --context docker-desktop -n monitoring get deployments
    kubectl --context docker-desktop -n ai-devops get deployments

Verify that all five monitoring deployments are ready:

- Prometheus
- Grafana
- kube-state-metrics
- Loki
- Alloy

### Grafana access

    kubectl --context docker-desktop -n monitoring port-forward svc/grafana 3000:3000 --address 127.0.0.1

Open http://127.0.0.1:3000 in a browser.

Login as admin using the locally provisioned password.
Keep the Kubernetes Secret synchronized with any UI password change.

In Grafana Explore, select Loki and query:

    {service="ai-devops-platform"} |= "http_request"

Use a recent time range and generate application requests
when verifying fresh logs.

### Verification outcome

Both Laxmi Solanki and Upasana Parmar successfully completed
M6 runtime verification, including application health,
Prometheus targets, alert rules and centralized logging.

### Known limitations

- Monitoring data is ephemeral.
- Alertmanager notifications are not configured.
- Production high availability is not implemented.
- Internal Loki authentication is not enabled.
- Prometheus and Grafana depend on locally available images.
- Environment-specific Alloy settings may be required.
- Intermittent Alloy readiness and API communication timeouts
  were observed on Upasana's laptop. A controlled restart
  restored functionality, but the underlying cause remains
  unconfirmed.
- Long-term stability and complete fresh installation have
  not been established during final closure.

### M6 technical contract and verification

Dependencies: `prometheus-client==0.22.1` alongside Flask, pytest and python-dotenv. `app/main.py` exposes request counter `http_requests_total`, duration histogram `http_request_duration_seconds`, in-progress gauge `http_requests_in_progress` and platform environment information. `app/logging_config.py` emits JSON with timestamp, level, service, environment, event, method, endpoint, status and duration_ms. Successful health and metrics requests are suppressed from structured logs. Do not log secrets, raw query strings or headers; framework error logs may still contain sensitive data.

Use the actual successful Jenkins image tag, not an older M5 image. M6 uses Prometheus and Grafana local `latest` images, kube-state-metrics v2.15.0, Loki 3.5.0 and Alloy v1.8.3. The application namespace is `ai-devops`; monitoring namespace is `monitoring`. Preserve existing M4 resources. The base Alloy profile requests 25m CPU and 64Mi memory, limits 200m CPU and 128Mi memory; the optional profile above is environment-specific.

```powershell
$Context = 'docker-desktop'
$Base = '/api/v1/namespaces/monitoring/services/http:prometheus:9090/proxy'
(kubectl --context $Context get --raw "$Base/api/v1/targets" | ConvertFrom-Json).data.activeTargets | Select-Object health, scrapeUrl
(kubectl --context $Context get --raw "$Base/api/v1/rules" | ConvertFrom-Json).data.groups.rules | Select-Object name,state,health
python -m pytest -q
```

Expected: all targets up (application replicas plus three infrastructure/self targets), three healthy inactive rules at steady state, eleven tests passing, all five monitoring deployments ready, fresh INFO 200 and WARNING 404 logs visible in Loki, healthy application and independent M4 container.

Alert rules (60-second pending duration):

| Rule | PromQL |
|---|---|
| ApplicationUnavailable | `(sum(up{job="application"}) or vector(0)) == 0` |
| ApplicationReplicaMismatch | `kube_deployment_status_replicas_available{deployment="ai-devops-platform",namespace="ai-devops"} < kube_deployment_spec_replicas{deployment="ai-devops-platform",namespace="ai-devops"}` |
| ApplicationHttpErrors | `sum(rate(http_requests_total{job="application",status=~"5.."}[5m])) > 0` |

Controlled lab experiments verified on both laptops: scale application to zero and restore the original replica count; use a temporary pod ResourceQuota to prevent one extra replica, then restore count and remove the quota; generate HTTP 500 responses in an isolated temporary pod with temporary Prometheus scrape configuration, then allow the rate window to clear, restore original configuration and remove the pod. Never run these experiments on production. Preserve original replica counts and configuration before experiments. Verify recovery and inactive rules after each. The HTTP-error experiment requires careful temporary scrape configuration and is documented in the M6 guidebook; do not modify the normal application to introduce a permanent failure route.

Prometheus retention is 24h/200MB; Loki retention is configured for 24h. Storage is bounded and ephemeral, not durable backup. Grafana is exposed through loopback port-forward only. Do not commit Secret values. The eight dashboard panels cover targets, request rate, latency, HTTP errors, memory, CPU, available and desired replicas.

## M7 AI analysis operation

Run from the repository root with the virtual environment active. Confirm the intended Kubernetes context (`docker-desktop` by default) and healthy M6 monitoring. The engine uses the existing kubectl permissions; it is not a separate RBAC security boundary.

```powershell
python -m ai_engine.cli --help
python -m ai_engine.cli --detect-only
python -m ai_engine.cli
```

For optional cloud analysis, obtain an individual Gemini API key from Google AI Studio, verify quota and billing, and configure only the current PowerShell session:

```powershell
$SecureKey = Read-Host "Enter Gemini API key" -AsSecureString
$env:GEMINI_API_KEY = [System.Net.NetworkCredential]::new("", $SecureKey).Password
Remove-Variable SecureKey
$env:GEMINI_MODEL = "gemini-3.1-flash-lite"
python -m ai_engine.cli --ai
```

Never print or commit the key. A subscription does not establish API quota or billing. Cloud requests send allowlisted aggregate evidence rather than raw logs or pod names. Review provider data-use terms before enabling cloud mode. Remove the session key with `Remove-Item Env:GEMINI_API_KEY` when finished.

```powershell
New-Item -ItemType Directory -Force ai_engine/evidence
$Stamp = Get-Date -Format "yyyyMMdd-HHmmss"
python -m ai_engine.cli --detect-only --output "ai_engine/evidence/application-$Stamp.json"
python -m ai_engine.cli --output "ai_engine/evidence/local-$Stamp.json"
python -m ai_engine.cli --ai --output "ai_engine/evidence/gemini-$Stamp.json"
```

Reports refuse to overwrite existing files. Analysis reports use schema version 1. Detection-only output contains application metadata. `--project-root` selects the repository to inspect. Exit code 0 indicates successful CLI execution, not healthy infrastructure or successful cloud generation.

Modes: `rule_based` (local), `gemini` (validated cloud response), `rule_based_fallback` (provider unavailable). Inspect `health_status`, `findings`, `ai_analysis` and `provider_error`. `healthy_observed` is limited to collected evidence, not a guarantee. Missing metrics are not zero measurements. Possible causes are hypotheses; recommendations are advisory and never executed automatically. The initial P95 latency threshold is one second, not a measured SLO.

Troubleshooting: check kubectl context, monitoring services and collection errors; check model access, quota and connectivity if fallback occurs. Use local mode when cloud access is unavailable. Do not expose credentials or commit individual reports. Marker detection is not full source-code understanding or automatic configuration generation.

## M8 and M9 operation

Follow [M8 operations](docs/m8-recovery.md) and [M9 dashboard operations](docs/m9-dashboard.md). From the project root with the existing virtual environment active and Docker Desktop Kubernetes ready:

```powershell
python -m pytest -q
python -m m9_dashboard.server
```

Open http://127.0.0.1:8090/. Use one dashboard process and do not run concurrent recovery or deployment commands. Optional Gemini credentials are configured in the server terminal using the M7 secure prompt. No new Python dependency is required. Keep the dashboard loopback-only and deploy only trusted source.

# 18. Automated Testing

With the virtual environment activated, run `python -m pytest -q`. The M6 baseline is **11 passed** on both members' laptops and Jenkins builds. Tests cover application health, metrics and structured logging behavior, including severity, endpoint normalization and suppression of routine successful probe logs. Historical M1–M6 test counts are not current expectations. The M7 acceptance baseline is **38 passed**: 11 regression, 5 analysis, 5 CLI and 17 resilience tests. Jenkins copies `ai_engine/` into its isolated test container. Tests use synthetic data and mocked providers; no live API key is needed.

The M8 baseline is 47 tests; M9 adds 12 for a current acceptance baseline of **59 passed**, verified locally and required in Jenkins. Live Docker/Kubernetes and browser acceptance are separate from unit tests.

# 19. Pytest Configuration

The project contains:

``` text
pytest.ini
```

Current configuration:

``` ini
[pytest]
pythonpath = .
testpaths = tests
```

### Purpose

``` ini
pythonpath = .
```

Adds the project root to Python's import path so application modules can
be imported reliably during testing.

``` ini
testpaths = tests
```

Tells pytest to look for tests inside the `tests/` directory.

------------------------------------------------------------------------

# 20. Git Development Workflow

Development should be performed using feature branches.

Do not normally develop directly on `main`.

## Update local `main`

``` bash
git checkout main
git pull --ff-only origin main
```

## Create a feature branch

``` bash
git checkout -b feature/<feature-name>
```

Example:

``` bash
git checkout -b feature/m1-documentation
```

## Check changes

``` bash
git status
```

## Stage changes

``` bash
git add -- <explicit-file-paths>
```

## Commit changes

``` bash
git commit -m "feat: add project documentation"
```

## Push the feature branch

``` bash
git push -u origin feature/<feature-name>
```

## Create Pull Request

Create a Pull Request on GitHub:

``` text
feature/<feature-name>
        │
        ▼
      main
```

Changes should be reviewed and merged through the Pull Request workflow. Select **Create a merge commit** to preserve ancestry. Verify clean local main, equality with origin/main and feature ancestry after merging. Avoid direct pushes and protection bypasses.

------------------------------------------------------------------------

# 21. Git Safety

The following should not be committed:

``` text
venv/
.venv/
.env
__pycache__/
.pytest_cache/
*.pyc
**/.terraform/
*.tfstate
*.tfstate.*
*.tfvars
*.tfvars.json
*.tfplan
tfplan
infrastructure/evidence/
kubernetes/evidence/
kubernetes/overlays/local-runtime/
ai_engine/evidence/
recovery_engine/evidence/
m9_dashboard/runtime/
Local Secret manifests and kubeconfig files
```

The following should be committed:

``` text
Jenkinsfile
jenkins/Dockerfile
Dockerfile (or dockerfile, as tracked)
.dockerignore
app/
tests/
docs/
infrastructure/terraform/ (HCL, .terraform.lock.hcl, terraform.tfvars.example)
infrastructure/ansible/ (common configuration and roles)
infrastructure/scripts/
kubernetes/base/
kubernetes/overlays/local/
kubernetes/examples/secret.example.yaml
kubernetes/scripts/
config/
.env.example
.gitignore
README.md
pytest.ini
requirements.txt
```

------------------------------------------------------------------------

# 22. Important Environment Rules

### Rule 1 --- Use the project virtual environment

Before running Python-related commands, verify that the terminal is
using:

``` text
venv\Scripts\python.exe
(or .venv\Scripts\python.exe)
```

### Rule 2 --- Install dependencies using `requirements.txt`

Use:

``` powershell
python -m pip install -r requirements.txt
```

### Rule 3 --- Update `requirements.txt`

Whenever a new Python dependency is intentionally added to the project,
update:

``` text
requirements.txt
```

so that another developer and future CI/CD environments can reproduce
the same dependency setup.

### Rule 4 --- Never commit `.env`

Use:

``` text
.env.example
```

for documenting required environment variables.

Keep actual local configuration in:

``` text
.env
```

### Rule 5 --- Run tests before committing

Use:

``` powershell
python -m pytest
```

A change should not be considered ready until the automated tests pass.

------------------------------------------------------------------------

# 23. Troubleshooting

## Python points to the wrong environment

Run:

``` powershell
python -c "import sys; print(sys.executable)"
```

If the output does not point to:

``` text
venv\Scripts\python.exe
(or .venv\Scripts\python.exe)
```

activate the virtual environment:

``` powershell
if (Test-Path .\.venv\Scripts\Activate.ps1) {
    . .\.venv\Scripts\Activate.ps1
} elseif (Test-Path .\venv\Scripts\Activate.ps1) {
    . .\venv\Scripts\Activate.ps1
} else {
    throw 'Virtual environment not found; follow section 10 first.'
}
```

------------------------------------------------------------------------

## Pytest cannot import the application

First make sure you are running pytest from the project root:

``` powershell
python -m pytest
```

Then verify that `pytest.ini` exists at the project root:

``` text
project-root/
└── pytest.ini
```

The configuration should contain:

``` ini
[pytest]
pythonpath = .
testpaths = tests
```

------------------------------------------------------------------------

## Flask is not installed

With the virtual environment activated:

``` powershell
python -m pip install -r requirements.txt
```

------------------------------------------------------------------------

## `.env` appears in Git status

Check `.gitignore` and make sure it contains:

``` text
.env
```

Then run:

``` powershell
git status
```

------------------------------------------------------------------------

## Jenkins configuration or build failure

Check the failed stage and console output. For an invalid image name, supply a supported lowercase name and rebuild. For a failed pytest assertion, correct the source, test locally, commit and push before rebuilding. The corrected Jenkinsfile initializes parameters explicitly with defaults. Do not bypass validation or disable failure propagation. See [Jenkins troubleshooting and security](docs/jenkins-cicd.md#13-troubleshooting-and-security).

# 24. Development Principles

The project will follow these principles throughout development:

### Reproducibility

The same project should be reproducible on different development and CI
environments.

### Automation

Manual repetitive DevOps tasks should progressively be automated.

### Testing

Changes should be validated through automated tests wherever practical.

### Observability

The deployed application should eventually expose useful health,
metrics, and logging information.

### Security

Secrets should not be stored in source code or committed to Git.

### Infrastructure as Code

Infrastructure and deployment configuration should eventually be
represented as version-controlled code.

### Continuous Improvement

The platform will be developed incrementally through milestones rather
than implementing the entire system at once.

------------------------------------------------------------------------

# 25. Project Roadmap

The project is planned to progress through the following stages.

## M0 --- GitHub Repository & Collaboration Setup

-   Repository creation
-   Repository configuration
-   Branch strategy
-   Collaboration setup
-   Git workflow

**Status: Completed**

------------------------------------------------------------------------

## M1 --- Project Foundation & Local Development Environment

-   Flask application
-   Health endpoint
-   Python virtual environment
-   Dependency management
-   Automated tests
-   Environment configuration
-   Documentation

**Status: Completed**

------------------------------------------------------------------------

## M2 --- Docker Containerization

**Status: Completed**

Completed work:

-   Verified Docker Desktop and Docker Engine.
-   Prepared the Flask application for containerization.
-   Created `.dockerignore`.
-   Created the Dockerfile.
-   Built the `ai-devops-platform:m2.10` image.
-   Ran the `ai-devops-platform-m2` container.
-   Verified host-to-container port mapping on port `5000`.
-   Tested `/` and `/health`.
-   Tested runtime environment variable override.
-   Added and verified Docker `HEALTHCHECK`.
-   Tested container failure and recovery.
-   Committed Docker changes through a feature branch.
-   Created and merged the M2 GitHub Pull Request into `main`; see individual verification records for the actual PR details.
-   Performed final Docker and Git verification on `main`.

------------------------------------------------------------------------

## M3 --- Jenkins CI/CD

**Status: Completed.**

Completed technical work:

- Jenkins installation, Docker integration and GitHub checkout.
- Automated dependency installation and pytest in a temporary container.
- Buildx image creation, build-number tags and revision labels.
- Intentional test failure and recovery verification.
- Controlled parameters, validation, alternative builds and invalid-input rejection.

The CI implementation produces local Docker images reused by M4. Registry publishing and Jenkins-triggered deployment remain future work. See [M3 guide](docs/jenkins-cicd.md) and individual closure records.

------------------------------------------------------------------------

## M4 --- Infrastructure Automation

**Status: Completed by both members (19 December 2026).**

- Dedicated Terraform-managed local Docker network and container.
- Configurable image, environment, host port and restart policy.
- Ansible operational configuration and live verification under WSL2.
- Dynamic Terraform output export and unified operator-approved deployment.
- Verification procedures for idempotency, outage recovery, drift reconciliation and controlled teardown/recreation.

See [M4 guide](docs/infrastructure-automation.md) and individual verification records.

------------------------------------------------------------------------

## M5 --- Kubernetes Deployment

**Status: Completed by both members (19 December 2026).**

- Docker Desktop Kubernetes hosts the reference workload in namespace `ai-devops` using Kustomize, a Deployment and a ClusterIP Service.
- ConfigMaps and a locally managed Opaque Secret supply configuration; startup, readiness and liveness probes use `/health`.
- Manual scaling, native self-healing, rolling updates, rollback and controlled failure experiments form the verification procedure.
- PowerShell scripts validate, deploy and verify the selected existing local CI image. The default image is resolved from Terraform outputs; M4 resources remain separate.
- Namespace recreation and repeated deployment test reproducibility and idempotency. Individual results and closure are recorded separately.

The reconciled baseline uses two replicas, 3-second HTTP probe timeouts, CPU requests/limits of 100m/250m and memory requests/limits of 64Mi/128Mi per container. Service account token mounting and privilege escalation are disabled; all Linux capabilities are dropped and seccomp uses RuntimeDefault. The common verifier executes 88 checks with host access enabled for the accepted two-replica explicit-image baseline. Both members have passed this runtime baseline; formal Git closure was subsequently completed by both members.

See [M5 guide](docs/kubernetes-deployment.md).

------------------------------------------------------------------------

## M6 --- Monitoring & Observability

**Status: Completed.** Metrics, dashboards, three alert rules, structured logs, Loki and Alloy implemented and verified by both members. See section 17 for operation and limitations.

## M7 --- AI-Powered DevOps Analysis

Implemented; completion is assessed per member using the verification criteria below. See sections 3, 4, 17 and 18 for capabilities, operation and tests. Automatic deployment configuration generation and validation remain future work.

------------------------------------------------------------------------

## M8 --- Failure Simulation & Recovery

Implemented: approved F01/F02, guarded restoration and incident evidence. Individual acceptance is recorded separately. F03/F04 live injection remains deferred.

## M9 --- Integration & Final Validation

Implemented: centralized dashboard, trusted Flask/static onboarding, generated configuration, direct deployment, reference observability and recovery. Individual runtime, CI and Git acceptance remain required. Webhooks, registry, broader framework support and production hardening remain future work.

# 26. Final Project Goal

The final goal is to create a reusable AI-assisted DevOps platform where
a supported application can progress through an automated DevOps
lifecycle:

``` text
Developer
    │
    ▼
GitHub
    │
    ▼
CI/CD Pipeline
    │
    ├── Build
    ├── Test
    ├── Security/Quality Checks
    │
    ▼
Docker
    │
    ▼
Kubernetes
    │
    ▼
Running Application
    │
    ├── Metrics
    ├── Logs
    └── Health Information
             │
             ▼
        AI Analysis
             │
             ▼
      Problem Detection
             │
             ▼
       Root Cause Analysis
             │
             ▼
     Recommended Actions
```

The objective is not simply to create a deployment pipeline for one
Flask application.

The project aims to demonstrate how **application-agnostic DevOps
automation, observability, and AI-assisted troubleshooting can work
together to reduce the time and effort required to build, deploy,
monitor, diagnose, and recover supported applications.**

The current Flask application is therefore a **reference workload for
developing and validating the platform**, while the final showcase
should demonstrate the platform concept rather than making Flask itself
the central product.

------------------------------------------------------------------------

# 27. Historical M0–M2 Verification and Subsequent Milestone Evidence

M0, M1, and M2 have been completed. The following checks have been
verified during development:

``` text
[x] Repository is configured correctly
[x] Feature-branch workflow is used
[x] Python virtual environment works
[x] Dependencies install successfully
[x] Flask application starts
[x] GET / works
[x] GET /health works
[x] pytest configuration is present
[x] .env is ignored by Git
[x] .env.example is present
[x] Docker Desktop/Engine works
[x] Dockerfile is present and tracked
[x] .dockerignore is present and tracked
[x] Docker image builds successfully
[x] Docker container starts successfully
[x] Host port 5000 maps to container port 5000
[x] Docker runtime environment override was tested
[x] Docker HEALTHCHECK reports healthy
[x] Container failure and recovery were tested
[x] Docker endpoints return HTTP 200
[x] M2 changes were merged through the Pull Request workflow
[x] Local main is synchronized with origin/main
[x] Working tree is clean
```

### Historical M2 Docker verification state

``` text
Docker image:
ai-devops-platform:m2.10

Container:
ai-devops-platform-m2

Container state:
running

Health:
healthy

GET /:
HTTP 200

GET /health:
HTTP 200
```

------------------------------------------------------------------------

### M3 CI verification baseline (12 December 2026)

| Scenario | Expected outcome |
|---|---|
| Successful baseline | Local versioned Docker image created |
| Intentional failing health test | Pipeline fails; packaging skipped |
| Restored correct test | Successful build |
| Default parameters | All five stages succeed |
| Alternative image name and testing environment | Successful build with selected image name |
| Invalid image name | Configuration validation fails; later stages skipped |
| Restored default parameters | Successful build with revision label |

Both members have supplied successful final default-parameter builds and local pytest results. The individual [verification results](docs/verification-results.md) record build numbers, observed outcomes, image IDs, source revisions and any inferred experiment classifications. M4 includes runtime smoke tests and identity verification of the selected local CI artifact; consult the individual records for results. The earlier M2 state above is historical, not a claim that the application container is currently running.

------------------------------------------------------------------------

### M4 infrastructure verification contract

| Scenario | Expected outcome |
|---|---|
| Normal deployment and repeat execution | Healthy endpoints; no unnecessary changes |
| Invalid Terraform inputs | Validation rejects invalid values |
| Runtime environment override | Testing environment verified, then development restored |
| Incorrect expected resource identity | Ansible assertion fails |
| Stopped application | HTTP and Ansible detect outage; reviewed recovery restores service |
| Operational manifest drift | Check mode predicts correction; normal Ansible run restores contents |
| Restart policy drift | Terraform reconciles declared policy; Ansible verifies it |
| Controlled teardown and recreation | Dedicated resources recreated; unrelated inventories preserved |
| Final recovery verification | No Terraform changes; Ansible idempotent; regression test passes |

These are common verification criteria, not a claim that every member has completed them. See [individual verification results](docs/verification-results.md).

### M5 Kubernetes verification contract

Expected outcomes: exact local image identity, healthy endpoints, correct configuration and probes, scaling and recovery, safe rollback, 88 checks with host access for the accepted explicit-image baseline, repeat deployment without unwanted recreation, and preserved M4 resources. See [individual verification results](docs/verification-results.md) for actual outcomes.

### M7 verification contract

Expected: 38 automated tests pass locally and in Jenkins; application detection identifies Python and Flask; local and cloud reports parse as JSON; actual Gemini mode is confirmed independently; missing-key fallback preserves deterministic findings; evidence remains ignored; reviewed feature branch is merged and main synchronized. Record individual results separately. Synthetic failure tests do not replace M8 live failure/recovery experiments.

# 28. Milestone Summary

``` text
M0  GitHub Repository & Collaboration       Completed
M1  Project Foundation & Local Development  Completed
M2  Docker Containerization                 Completed
M3  Jenkins CI/CD                           Completed
M4  Infrastructure Automation              Completed
M5  Kubernetes Deployment                  Completed
M6  Monitoring & Observability              Completed
M7  AI-Powered DevOps Analysis              Implemented; individual acceptance
M8  Failure Simulation & Recovery           Implemented; individual acceptance
M9  Integration & Final Validation          Implemented; individual acceptance
```

M0–M6 are completed by both members. M7 is implemented and eligible for individual closure after successful runtime, CI, merge and documentation verification. M8 and M9 are implemented; individual acceptance is recorded separately. Individual evidence remains separate.

The next milestones should continue to use the current Flask reference
workload while keeping the CI/CD and deployment design sufficiently
modular to support additional application types later.

# 29. Architecture Decision Notes

These decisions should be treated as the current project direction
unless a later milestone explicitly revises them.

### Decision 1 --- Current application

Keep the existing Flask application as the reference workload through
the current CI/CD foundation.

### Decision 2 --- Final application

The final showcase may evolve the reference workload into a more
realistic small application/dashboard with an API, database,
health/metrics endpoints, and other features that strengthen the
demonstration.

### Decision 3 --- Framework

Flask remains the current framework. FastAPI is a possible future choice
if the final application becomes strongly API-oriented. A framework
migration is not required merely for modernization.

### Decision 4 --- Platform scope

The platform should be designed around a reusable deployment workflow
rather than around Flask-specific assumptions.

### Decision 5 --- Application portability

Docker is the primary standardization boundary. Applications that can
satisfy the platform's deployment contract can potentially use the same
CI/CD, containerization, infrastructure, Kubernetes, monitoring, and
AI-analysis layers.

### Decision 6 --- AI application onboarding

M7 implements repository-marker detection; M9 generates configuration deterministically for simple Flask and static HTML. General AI-driven inference remains future work.

### Decision 7 --- Final demonstration

The strongest final demonstration should show:

``` text
Application
    ↓
GitHub
    ↓
Jenkins
    ↓
Test
    ↓
Docker
    ↓
Kubernetes
    ↓
Monitoring
    ↓
Failure Simulation
    ↓
AI Analysis
    ↓
Root Cause / Recommendations
    ↓
Recovery
```

Where feasible, the final showcase should also demonstrate that the
platform can handle more than one application workload.

### Decision 8 --- Parameterized CI and trust boundary

Keep the Python application contract (`app/`, `tests/`, `requirements.txt`, `pytest.ini`) and port 5000 for the reference workload. Expose controlled test runtime, image name, Dockerfile path and test environment parameters. Validate input before tests and image creation. Disable concurrent builds of this job. Preserve build-number tags and Git revision labels for traceability.

The local Jenkins root/socket setup is for trusted academic use only. Production isolation, dependency pinning, fresh-job initialization testing, Python 3.12 testing, alternative Dockerfile selection and a second application remain unverified or future work. AI analysis and automated remediation are not implemented in M3.

### Decision 9 --- Local infrastructure ownership and recovery boundary

Terraform owns the dedicated Docker network and application container. Ansible manages the private operational manifest and verifies the actual runtime; it does not independently provision those Terraform resources. The local image is referenced rather than destroyed with infrastructure. Keep state, saved plans, local variables and evidence out of Git. Docker access is privileged and must remain restricted to trusted users.

Recovery is operator-approved automation, not autonomous AI self-healing. A stopped container was observed to disappear during Terraform planning with the locked Docker provider; refresh is not guaranteed to be side-effect free. Ansible check mode can predict a template change and then fail a content assertion because the file remains unmodified. Reproducibility covers local infrastructure with installed prerequisites and a retained image, not a fresh machine or stateful application. At M4, AI analysis was future work; M7 now provides read-only analysis. Registry publishing and production security remain future work; centralized monitoring is implemented in M6. M5 implements a separate local Kubernetes deployment.

### Decision 10 --- Local Kubernetes deployment boundary

```text
Existing local CI image (Terraform outputs or explicit tag)
    -> PowerShell validation and Kustomize public manifests
    -> Namespace + ConfigMap + protected local Secret
    -> Deployment -> ReplicaSet -> Pods (port 5000)
    -> ClusterIP Service -> local port-forward (5002)
    -> Automated verification of health, identity and configuration
```

M4 Terraform/Ansible resources remain independent. Jenkins is not automatically invoked. Native Kubernetes recovery is not AI-driven remediation. No registry, HPA or production availability guarantee is implemented. M6 adds monitoring. Reproducibility covers an existing local cluster with retained prerequisites, not a fresh machine.

### Decision 11 --- Observability boundary

M6 provides metrics, alerts and centralized logs for later AI analysis. No autonomous recovery, external alert notification, production HA or long-term stability guarantee is claimed. Keep the root README current after every milestone; retain supporting guides and individual evidence separately.

### Decision 12 --- AI analysis boundary

M7 is host-side, read-only and local-first. Cloud AI is opt-in, with allowlisted aggregate data and validated structured responses. Deterministic findings remain authoritative for observed health; AI suggestions are hypotheses and advisory only. No autonomous remediation, configuration generation, production reliability guarantee or unrestricted application onboarding is claimed. M8 will evaluate live failure and operator-controlled recovery.

### Decision 13 --- M8/M9 execution and trust boundary

M8 recovery is predefined, journaled and explicitly approved. M9 uses a single local worker, trusted source only, fixed application port 8080, root HTTP probes and isolated namespaces. Gemini advice is not executed. Source filtering and non-root containers are not a sandbox. No automatic GitHub push trigger, arbitrary repair or production-grade authentication is implemented. Runtime history is private and ignored.

## License

This project is developed as an academic final-year project.
