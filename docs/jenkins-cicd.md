# Milestone 3 — Jenkins CI/CD

AI DevOps Platform — Common implementation guide for Laxmi Solanki and Upasana Parmar

Technical baseline: M3 CI implementation and M4 integration, 13 December 2026. This is common documentation intended to be identical in both repositories. Local settings and actual evidence belong in [environment-profile.md](environment-profile.md) and [verification-results.md](verification-results.md), respectively (created in M3.9.6).

## 1. Purpose and scope

M3 establishes continuous integration for the Flask reference workload: GitHub checkout, configuration validation, environment checks, isolated pytest execution and local Docker image creation. Builds are manually triggered in Jenkins; automated deployment triggered by Jenkins, registry publication, webhooks, AI diagnosis and remediation are not part of the M3 implementation. M4 adds a separate operator-initiated local deployment workflow that consumes the M3 image.

## 2. Prerequisites

- Completed M1 and M2; Git, Python 3.13, VS Code and Docker Desktop in Linux container mode.
- Internet access for base images, dependencies and GitHub; an available Jenkins host port.
- Trusted local development environment. Docker socket access is highly privileged.

### Select your existing environment

Run PowerShell from your own project root. These commands read the tracked application Dockerfile name and Git remote rather than assuming a member's path. Check that the outputs match your own environment profile. The Jenkins port is entered interactively because it varies by installation.

```powershell
$RepositoryUrl = git remote get-url origin
$DockerfilePath = git ls-files | Where-Object { $_ -ceq 'Dockerfile' -or $_ -ceq 'dockerfile' }
$JenkinsPort = Read-Host 'Enter your Jenkins host port from your environment profile'
$JenkinsUrl = "http://localhost:$JenkinsPort"
$RepositoryUrl
$DockerfilePath
$JenkinsUrl
```

Exactly one root application Dockerfile should be listed. If not, stop and inspect the repository. Do not confuse it with `jenkins/Dockerfile`. Use the existing virtual environment (`venv` or `.venv`) as appropriate. For a fresh clone, use your own GitHub repository URL and check out the appropriate implementation branch before running these commands. Do not recreate an existing environment.

```powershell
if (Test-Path .\.venv\Scripts\Activate.ps1) {
    . .\.venv\Scripts\Activate.ps1
} elseif (Test-Path .\venv\Scripts\Activate.ps1) {
    . .\venv\Scripts\Activate.ps1
} else {
    python -m venv venv
    . .\venv\Scripts\Activate.ps1
}
python -m pip install -r requirements.txt
python -m pytest -v
docker version
docker context show
```

Expect one passing health test. Stop if installation or testing fails. M3 uses `feature/m3-jenkins-cicd`; after merge use the appropriate branch. Never switch branches with unsaved changes.

## 3. Architecture

```text
Windows host / Docker Desktop (Linux engine)
    Jenkins controller (selected host port -> container 8080)
      |-- jenkins_home -> /var/jenkins_home
      |-- /var/run/docker.sock -> host Docker engine
      |-- GitHub checkout -> Jenkins workspace
      |-- configuration validation
      |-- Git, Docker and Buildx checks
      |-- temporary Python test container -> pytest -> cleanup
      `-- Buildx --load -> local versioned application image
```

The test and application containers are created by the shared Docker engine; they are not nested Docker daemons inside Jenkins.

## 4. Custom Jenkins image

Create `jenkins/Dockerfile` with the following verified contents:

```dockerfile
FROM jenkins/jenkins:lts-jdk21

USER root

RUN apt-get update \
    && apt-get install -y --no-install-recommends docker-cli docker-buildx \
    && rm -rf /var/lib/apt/lists/*

USER jenkins
```

From the repository root:

```powershell
docker build -t ai-devops-jenkins:lts-jdk21-buildx -f .\jenkins\Dockerfile .\jenkins
docker image inspect ai-devops-jenkins:lts-jdk21-buildx --format '{{.Id}}'
```

The base image and package versions are not pinned; a later build may install different versions. Both implementations used Java 21, Docker CLI and Buildx inside Jenkins. See the individual environment profile for observed version numbers.

## 5. Jenkins container setup

The following is the equivalent startup configuration for a **new local setup only**. Do not execute it over an existing running Jenkins container. Check ports and existing containers first.

```powershell
docker ps -a
docker volume create jenkins_home
docker run -d --name jenkins --restart unless-stopped --user root -p "127.0.0.1:${JenkinsPort}:8080" -v jenkins_home:/var/jenkins_home -v /var/run/docker.sock:/var/run/docker.sock ai-devops-jenkins:lts-jdk21-buildx
```

Both verified environments published their respective web port and `50000:50000` on all interfaces. The command above intentionally restricts the web port to loopback and omits the unused inbound-agent port as a safer fresh-install default. This is a proposed safer variant, not a separately tested deployment. Root and the Docker socket still confer powerful host access; only trusted users and trusted repositories should be allowed to run builds.

Open the address stored in `$JenkinsUrl`. For a new volume, obtain the initial administrator password locally:

```powershell
docker exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword
```

Complete the setup wizard, install suggested plugins including Pipeline and Git support, create an administrator account and retain authentication. Never share the initial password or credentials. A reused configured volume does not require the initial setup again.

Verify:

```powershell
docker exec jenkins java -jar /usr/share/jenkins/jenkins.war --version
docker exec jenkins java -version
docker exec jenkins git --version
docker exec jenkins docker version
docker exec jenkins docker buildx version
docker exec jenkins id
docker inspect jenkins --format '{{json .Mounts}}'
docker ps --filter 'name=jenkins'
```

### Persistent data and backup

`jenkins_home` contains jobs, configuration, build history and sensitive Jenkins data. Before replacing an existing controller, stop it, take a protected backup and verify the archive. Example PowerShell procedure (maintenance only; not required for the current documentation step):

```powershell
$backup = Join-Path $HOME ('jenkins-backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Path $backup
docker stop jenkins
docker run --rm -v jenkins_home:/source:ro --mount "type=bind,source=$backup,target=/backup" alpine sh -c 'tar -czf /backup/jenkins_home.tar.gz -C /source .'
docker run --rm --mount "type=bind,source=$backup,target=/backup,readonly" alpine tar -tzf /backup/jenkins_home.tar.gz
Get-Item (Join-Path $backup 'jenkins_home.tar.gz')
docker start jenkins
```

Check each command succeeds before proceeding. Archive readability does not prove full restoration; test restoration separately using an isolated volume. Never run two Jenkins controllers against the same home volume. Preserve the stopped `jenkins-pre-buildx` container and existing images during M3 verification. Backups may contain secrets and must not be committed to Git.

## 6. GitHub Pipeline job

In Jenkins, create a Pipeline job named `ai-devops-platform-ci`. Under Pipeline configuration select **Pipeline script from SCM**, SCM **Git**, repository URL printed by `$RepositoryUrl`, branch `*/feature/m3-jenkins-cicd`, script path `Jenkinsfile`, and lightweight checkout if available. The verified checkouts required no configured checkout credentials; private repositories require appropriately scoped Jenkins credentials. Save the job. Use Build Now for initial registration or Build with Parameters when available. Do not configure duplicate manual parameters.

## 7. Final Jenkinsfile

The complete listing below represents the shared M3 Jenkins pipeline logic, with line endings normalized. Earlier implementations used different application Dockerfile naming conventions. The common reference uses uppercase `Dockerfile` for both the `DOCKERFILE_PATH` parameter default and its environment fallback. Consult individual verification records for the tested fallback correction and build numbers.

Always use the exact case of the tracked root application Dockerfile in the respective repository. Linux paths are case-sensitive. Consult the individual environment profile and verification results for repository-specific configuration and tested revisions. Do not rename a working file or replace a verified Jenkinsfile during documentation work.

```groovy
pipeline {
    agent any

    options {
        skipDefaultCheckout()
        disableConcurrentBuilds()
    }

    parameters {
        choice(
            name: 'TEST_IMAGE',
            choices: [
                'python:3.13-slim',
                'python:3.12-slim'
            ],
            description: 'Python Docker image used for automated testing'
        )

        string(
            name: 'IMAGE_NAME',
            defaultValue: 'ai-devops-platform',
            description: 'Local application Docker image name',
            trim: true
        )

        string(
            name: 'DOCKERFILE_PATH',
            defaultValue: 'Dockerfile',
            description: 'Relative path to the application Dockerfile',
            trim: true
        )

        choice(
            name: 'APP_ENV',
            choices: [
                'development',
                'testing'
            ],
            description: 'Application environment used during automated testing'
        )
    }

    environment {
        TEST_IMAGE = "${params.TEST_IMAGE != null ? params.TEST_IMAGE : 'python:3.13-slim'}"
        IMAGE_NAME = "${params.IMAGE_NAME != null ? params.IMAGE_NAME : 'ai-devops-platform'}"
        DOCKERFILE_PATH = "${params.DOCKERFILE_PATH != null ? params.DOCKERFILE_PATH : 'Dockerfile'}"
        APP_ENV = "${params.APP_ENV != null ? params.APP_ENV : 'development'}"
    }

    stages {
        stage('Checkout') {
            steps {
                echo 'Checking out source code from GitHub...'
                checkout scm
                sh 'git log -1 --oneline'
                sh 'ls -la'
            }
        }

        stage('Validate Configuration') {
            steps {
                echo 'Validating reusable pipeline configuration...'

                sh '''
                    set -eu

                    case "$TEST_IMAGE" in
                        python:3.13-slim|python:3.12-slim)
                            ;;
                        *)
                            echo "ERROR: Unsupported test image."
                            exit 1
                            ;;
                    esac

                    if ! printf '%s\\n' "$IMAGE_NAME" | grep -Eq '^[a-z0-9]+([._-][a-z0-9]+)*$'; then
                        echo "ERROR: Invalid local Docker image name."
                        exit 1
                    fi

                    case "$DOCKERFILE_PATH" in
                        ""|/*|*..*)
                            echo "ERROR: Invalid Dockerfile path."
                            exit 1
                            ;;
                    esac

                    if [ ! -f "$DOCKERFILE_PATH" ]; then
                        echo "ERROR: Dockerfile not found: $DOCKERFILE_PATH"
                        exit 1
                    fi

                    WORKSPACE_ROOT=$(realpath .)
                    RESOLVED_DOCKERFILE=$(realpath -- "$DOCKERFILE_PATH")

                    case "$RESOLVED_DOCKERFILE" in
                        "$WORKSPACE_ROOT"/*)
                            ;;
                        *)
                            echo "ERROR: Dockerfile must be inside the workspace."
                            exit 1
                            ;;
                    esac

                    case "$APP_ENV" in
                        development|testing)
                            ;;
                        *)
                            echo "ERROR: Unsupported application environment."
                            exit 1
                            ;;
                    esac

                    echo "Test image: $TEST_IMAGE"
                    echo "Application image name: $IMAGE_NAME"
                    echo "Dockerfile path: $DOCKERFILE_PATH"
                    echo "Test environment: $APP_ENV"
                    echo "Pipeline configuration validated successfully."
                '''
            }
        }

        stage('Verify Environment') {
            steps {
                echo 'Verifying Jenkins build environment...'
                sh 'git --version'
                sh 'docker version'
                sh 'docker buildx version'
            }
        }

        stage('Automated Tests') {
            steps {
                echo 'Running automated tests inside Docker...'

                sh '''
                    set -eu

                    TEST_CONTAINER=$(docker create \
                        -w /workspace \
                        -e "APP_ENV=$APP_ENV" \
                        -e APP_PORT=5000 \
                        "$TEST_IMAGE" \
                        sh -c "python --version && python -m pip install --no-cache-dir -r requirements.txt && python -m pytest -v")

                    trap 'docker rm -f "$TEST_CONTAINER" >/dev/null 2>&1 || true' EXIT

                    docker cp app "$TEST_CONTAINER":/workspace/
                    docker cp tests "$TEST_CONTAINER":/workspace/
                    docker cp requirements.txt "$TEST_CONTAINER":/workspace/
                    docker cp pytest.ini "$TEST_CONTAINER":/workspace/

                    docker start -a "$TEST_CONTAINER"

                    TEST_EXIT_CODE=$(docker inspect --format='{{.State.ExitCode}}' "$TEST_CONTAINER")

                    exit "$TEST_EXIT_CODE"
                '''
            }
        }

        stage('Build Docker Image') {
            steps {
                echo 'Building application Docker image...'

                sh '''
                    set -eu

                    IMAGE_TAG="${IMAGE_NAME}:ci-${BUILD_NUMBER}"
                    GIT_REVISION=$(git rev-parse HEAD)

                    echo "Building image: $IMAGE_TAG"
                    echo "Git revision: $GIT_REVISION"

                    docker buildx build \
                        --load \
                        -f "$DOCKERFILE_PATH" \
                        --label "org.opencontainers.image.revision=$GIT_REVISION" \
                        -t "$IMAGE_TAG" \
                        .

                    echo "Docker image built successfully: $IMAGE_TAG"

                    docker image inspect "$IMAGE_TAG" --format='Image ID: {{.Id}}'

                    docker images "$IMAGE_NAME"
                '''
            }
        }
    }

    post {
        success {
            echo 'Pipeline completed successfully.'
            echo "Docker image: ${env.IMAGE_NAME}:ci-${env.BUILD_NUMBER}"
        }

        failure {
            echo 'Pipeline failed. Check console output.'
        }
    }
}
```

The tracked [Jenkinsfile](../Jenkinsfile) is authoritative for each repository. Historical case variants are documented in the individual records; this is a common reference listing, not a new pipeline implementation.

## 8. Stage explanations

| Stage | Responsibility |
|---|---|
| Checkout | Explicit SCM checkout and revision logging. `skipDefaultCheckout()` avoids the redundant default checkout. |
| Validate Configuration | Restricts test image and environment choices, checks a simple local image-name pattern and verifies Dockerfile existence and containment in the workspace. |
| Verify Environment | Confirms Git, Docker connectivity and Buildx availability. |
| Automated Tests | Creates an isolated test container, copies application/test files and dependencies, runs pytest, and attempts cleanup on shell exit. |
| Build Docker Image | Uses Buildx to create and load a local image with a build-number tag and Git revision label. |

`disableConcurrentBuilds()` prevents simultaneous executions of this job, not other jobs. `set -eu` stops on unset variables or failing commands; a failing attached test-container command may exit before the explicit inspect step. The EXIT trap attempts cleanup even on that failure path; it is not a guarantee against abrupt host shutdown. No image is built if a prior stage fails.

## 9. Application contract and parameters

The application uses `app/`, `tests/`, `requirements.txt`, `pytest.ini`, the root application Dockerfile, port 5000, and `python -m pytest -v`. The health test asserts HTTP 200 and JSON status `healthy`. The application Dockerfile uses Python 3.13 slim and a fixed port-5000 health check.

| Parameter | Default | Supported alternatives |
|---|---|---|
| TEST_IMAGE | python:3.13-slim | python:3.12-slim (not independently tested) |
| IMAGE_NAME | ai-devops-platform | Simple lowercase local repository name, e.g. ai-devops-platform-demo |
| DOCKERFILE_PATH | Exact tracked root filename (`Dockerfile` or `dockerfile`) | Valid relative workspace file (alternative selection not independently tested) |
| APP_ENV | development | testing |

Explicit environment initialization supplies defaults when parameters are missing, while preserving empty strings for validation. APP_ENV affects the temporary testing container only. The final image defaults remain development and port 5000. TEST_IMAGE does not change the final Dockerfile's base image. This is configurable CI for compatible Python applications, not universal workload support.

## 10. Execute and verify

Choose Build with Parameters, retain defaults (check the exact Dockerfile case), click Build and inspect Console Output. Expected: five successful stages, one passing test, exit code 0, image generation and `Finished: SUCCESS`. Build numbers vary. Record the image tag printed in the console and use it in the following commands.

```powershell
$ImageTag = Read-Host 'Enter the exact successful image tag from Jenkins Console Output'
docker images --filter 'reference=ai-devops-platform*' --format '{{.Repository}} | {{.Tag}} | {{.ID}} | {{.Size}}'
docker image inspect $ImageTag --format '{{.Id}}'
docker image inspect $ImageTag --format '{{json .Config.Labels}}'
git rev-parse HEAD
docker image inspect $ImageTag --format '{{json .Config.Env}}'
docker ps -a --filter 'ancestor=python:3.13-slim'
git status
```

Compare the revision label with the checked-out Git commit, not blindly with a newer local HEAD. No remaining temporary test containers were observed in both final inventories. The expected final application environment is development and port 5000. Document actual results separately.

### Optional runtime smoke test (M3.10)

Both members verified earlier M3.6 images at the HTTP endpoints. Subsequent runtime verification is recorded separately in each repository's individual verification results.

Use the actual successful image tag from the preceding step. Check port 5000 and container name availability first; if either is occupied, stop and resolve the conflict without deleting unrelated resources. A successful image build alone does not establish runtime application behavior.

```powershell
$SmokeContainer = 'ai-devops-platform-m3-smoke'
docker ps -a --filter "name=$SmokeContainer"
Get-NetTCPConnection -LocalPort 5000 -State Listen -ErrorAction SilentlyContinue
```

Only if the name and port are free:

```powershell
docker run -d --name $SmokeContainer -p 127.0.0.1:5000:5000 $ImageTag
(Invoke-WebRequest http://localhost:5000/).StatusCode
Invoke-RestMethod http://localhost:5000/health
docker inspect $SmokeContainer --format '{{json .State.Health}}'
```

Allow the configured health check to execute; repeat the inspection if it initially reports `starting`. Expect HTTP 200, JSON status healthy, environment development and healthy container status. Stop only the container you created for this test; do not remove existing images.

```powershell
docker stop $SmokeContainer
```

## 11. Controlled failure and reusability experiments

M3.7: In a controlled feature-branch experiment only, change the existing health test's expected HTTP code from 200 to 500, verify local failure, commit and push, and build. Jenkins rejects the test and skips Docker image generation. Restore the original test from the successful baseline, verify pytest passes, commit and push, and rebuild. Do not repeat this experiment during normal setup or on main. Both failure and recovery commits are preserved as evidence.

M3.8: Use the same corrected Jenkinsfile for default parameters, then set IMAGE_NAME to `ai-devops-platform-demo` and APP_ENV to `testing`. Next submit `Invalid Image Name` with other defaults; expect validation exit 1, downstream stages skipped and no new image. Finally restore default parameters and rebuild. No source changes are required between these four builds.

Record each experiment in the individual verification file: actual build number, checkout revision, parameter values, failed stage (if any), pytest outcome, image tag and cleanup observation. Mark inferred classifications explicitly. A red build icon alone does not establish why a build failed. Preserve the original successful test and do not repeat already completed failure experiments during documentation work.

## 12. Image traceability and inventory

The local image tag is `<IMAGE_NAME>:ci-<BUILD_NUMBER>` and the OCI revision label records the full Git commit. A successful build creates a local artifact, not a registry upload or deployment. Build numbers are job-local and may differ across repositories. Record actual image IDs and sizes in the individual verification file, including preserved M2 images. Cached layers may retain older creation timestamps; tag, image ID, console output and revision label are better evidence of a specific build. A revision label is not a guarantee of byte-identical reproducibility. Preserve existing tags and avoid Docker pruning during milestone verification.

## 13. Troubleshooting and security

| Symptom | Action |
|---|---|
| TEST_IMAGE parameter not set | Use the final Jenkinsfile's explicit environment initialization and verify registered parameters. |
| Invalid local Docker image name | Supply a supported lowercase name without spaces. |
| Dockerfile not found | Check exact case and workspace-relative path; application file may be `Dockerfile` or `dockerfile`. |
| Jenkins executable not found | Check version using `java -jar /usr/share/jenkins/jenkins.war --version` inside the container. |
| desktop-windows builder unavailable | Verify active Linux context and Linux builders; do not switch engines for this project. |
| Docker connection failure | Verify Docker Desktop, socket mount and trusted execution permissions. |
| pytest failure | Inspect assertion and dependency output; fix application/test as appropriate before rebuilding. |

Restrict Jenkins access, maintain authentication, keep secrets out of logs and Git, protect backups, and avoid exposing the Docker socket to untrusted jobs. The current root/socket setup and all-interface port publication require hardening before production use. Review build authorization and ensure only trusted users can configure or trigger jobs. Unpinned dependencies and floating base image tags limit exact reproducibility. The image-name check is a limited validation rule, not a complete security boundary. Fresh-job initialization, Python 3.12, alternative Dockerfiles, another application and comprehensive malformed-input cases have not been independently tested.

## 14. Milestone status

M3.1–M3.8 establish the technical CI foundation, including automated testing, configuration validation and Docker image generation. Both members have successful default-parameter builds; consult their individual verification records for the exact scope of verified experiments.

M3 is the completed CI foundation on which the M4 reference implementation builds. Individual pull requests, merge commits, runtime checks and any outstanding verification items belong in the individual verification records. This common guide does not certify identical individual results or fresh-job initialization. The implementation remains local CI, not automated production CD or AI-powered remediation.

## 15. M4 integration — consume the existing CI artifact

M4 separates application artifact creation from infrastructure provisioning and configuration management. Jenkins continues to build and test the image; Terraform creates the dedicated Docker network and application container, while Ansible prepares an operational configuration manifest and verifies the deployed environment. The operator starts M4 independently from Windows PowerShell. No Jenkinsfile changes, new Jenkins stage or running Jenkins controller are required to deploy an already available image.

```text
GitHub -> Jenkins checkout -> validation -> pytest -> Buildx --load
                                              |
                                    successful local image
                                              |
Operator -> deploy-platform.ps1 -> Terraform network + container
                               -> export-ansible-vars.ps1 -> JSON
                               -> WSL run-ansible.sh -> Ansible verification
                               -> final Terraform plan + HTTP health
```

### Select and inspect the CI artifact

From the repository root in PowerShell, select an actual successful build tag recorded in your individual verification results. Do not assume the build number is shared between members.

```powershell
$ImageTag = Read-Host 'Enter the verified local Jenkins image tag'
$RawImage = docker image inspect $ImageTag
if ($LASTEXITCODE -ne 0) { throw 'Selected image is unavailable.' }
$Image = ($RawImage | Out-String | ConvertFrom-Json)[0]
$Image.Id
$Image.Config.Labels.'org.opencontainers.image.revision'
$Image.Config.Env
$Image.Config.Healthcheck
```

Confirm the image ID, revision label, expected application port 5000 and health check against the successful build evidence. The CI artifact must be available in the same Linux Docker engine used by Terraform and WSL. A build-number tag is not immutable; retain the recorded ID and revision for traceability. Do not silently replace a missing artifact with an unrelated tag.

### Configure and execute M4

Follow [Infrastructure Automation](infrastructure-automation.md) for prerequisites, Terraform initialization and local configuration. If the individual `infrastructure/terraform/terraform.tfvars` file does not exist, create it from `terraform.tfvars.example` as described there. Set `app_image` to the verified local image tag and use the appropriate Docker endpoint. Preserve existing local settings and never commit this file.

After completing the M4 prerequisites, run from the repository root (replace `Ubuntu` if your configured WSL distribution differs):

```powershell
& ".\infrastructure\scripts\deploy-platform.ps1" -WslDistribution Ubuntu -PlanOnly
"Plan-only exit code: $LASTEXITCODE"
```

Review the proposed changes, then run the full workflow:

```powershell
& ".\infrastructure\scripts\deploy-platform.ps1" -WslDistribution Ubuntu
"Deployment exit code: $LASTEXITCODE"
```

Approve with `APPLY` only when the fresh plan matches the intended dedicated M4 resources. For default local settings, the application is available at `http://127.0.0.1:5001` and `/health` returns healthy status and the selected environment. The script exports Terraform outputs for Ansible, verifies image and resource identities, and requires a final no-change plan. See the infrastructure guide for configurable values, offline provider setup, failure experiments and safety precautions.

### Ownership and limitations

| Component | Responsibility |
|---|---|
| Jenkins | Source checkout, CI validation, tests and local image creation |
| Terraform | Dedicated network, container and runtime settings |
| Ansible | Operational manifest, configuration assertions and application verification |
| PowerShell and WSL scripts | Operator-approved orchestration and exit-code handling |

Keep Jenkins jobs, images, volumes and previous milestone resources separate from the dedicated M4 lifecycle. Do not run Docker pruning or expose the Docker daemon to an insecure TCP endpoint. The M4 manifest is not Flask runtime configuration. Recovery is operator-approved, not autonomous self-healing. Local infrastructure reproducibility assumes installed prerequisites and an available CI image; it is not a fresh-machine or byte-identical image-build guarantee. Terraform provider refresh may have side effects, so plan-only mode is not a blanket guarantee against provider-side mutations. Individual experiment evidence belongs in the verification records, not this common guide.

Related documentation: [README](../README.md), [architecture](architecture.md), [project overview](project-overview.md), [infrastructure automation](infrastructure-automation.md), [environment profile](environment-profile.md), [verification results](verification-results.md).

## 16. M5 image handoff

M5 consumes an existing local CI image, resolved from Terraform outputs or explicitly selected by full tag. Verify the image ID and revision label against the actual CI artifact; the label alone does not prove reproducibility. M5 uses `imagePullPolicy: Never` and operator-initiated PowerShell deployment, not automatic Jenkins CD. M4 remains independent. See [M5 guide](kubernetes-deployment.md).
