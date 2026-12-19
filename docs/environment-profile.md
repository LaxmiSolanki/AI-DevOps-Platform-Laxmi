# Individual Environment Profile — Laxmi Solanki

**Baseline:** 12 December 2026, M3.9.6. This is an individual record, not shared configuration for the other member. Update it when the environment changes; retain historical evidence in [verification results](verification-results.md).

## 1. Repository and development environment

| Item | Actual configuration |
|---|---|
| Member | Laxmi Solanki |
| Repository | AI-DevOps-Platform-Laxmi |
| Git remote (`origin`) | https://github.com/LaxmiSolanki/AI-DevOps-Platform-Laxmi.git |
| Project root | `D:\_Sem_9\Project\AI-DevOps-Platform-Laxmi` |
| Operating environment | Windows, PowerShell, VS Code, Linux Docker containers |
| M3 feature branch | `feature/m3-jenkins-cicd` |
| Virtual environment | `venv` |
| Local Python | 3.13.13 |
| Local pytest | 9.1.1 |
| CI Git | 2.47.3 |
| Application Dockerfile | `Dockerfile` (case-sensitive in Linux) |
| Jenkins image definition | `jenkins/Dockerfile` |
| Pipeline definition | `Jenkinsfile` |

## 2. Docker and Jenkins versions

| Component | Observed version |
|---|---|
| Docker Desktop | 4.95.0 (242831) |
| Host Docker client / engine | 29.8.2 |
| Host context | `desktop-linux` |
| Engine architecture | linux/amd64 |
| BuildKit | v0.33.1 (`default` and `desktop-linux` builders running) |
| Jenkins | 2.568.3 |
| Java | Eclipse Temurin 21.0.12.1 LTS |
| Jenkins Docker CLI | 26.1.5+dfsg1 |
| Jenkins Buildx | 0.13.1+ds1 |
| CI Python (build 17) | 3.13.18 |
| CI pytest (build 17) | 9.2.0 |
| CI Flask (build 17) | 3.1.3 |
| CI python-dotenv (build 17) | 1.2.4 |

Dependency versions in the CI row are observed installed versions, not pinned requirements. Mutable image tags and unpinned packages can change later builds.

## 3. Jenkins runtime configuration

| Item | Actual configuration |
|---|---|
| Container name | `jenkins` |
| Container ID (short) | `adc659b76154` |
| Custom image | `ai-devops-jenkins:lts-jdk21-buildx` |
| Image ID (short) | `33419643e2f1` |
| Image size (reported) | 942 MB |
| Previous image | `ai-devops-jenkins:lts-jdk21-docker` (`99548f0416e2`, 856 MB) |
| Web URL | http://localhost:8080 |
| Web port mapping | Host 8080 → container 8080 |
| Agent port mapping | Host 50000 → container 50000 |
| Bind address | All host interfaces (IPv4 and IPv6 shown) |
| Restart policy | `unless-stopped` |
| Effective execution user | root (uid 0, gid 0) |
| Persistent volume | `jenkins_home` |
| Volume destination | `/var/jenkins_home` (read/write) |
| Volume driver | local |
| Volume creation timestamp | 2026-09-25T13:55:52Z |
| Socket source reported by inspect | `/run/host-services/docker.proxy.sock` |
| Socket destination | `/var/run/docker.sock` (read/write) |
| Job name | `ai-devops-platform-ci` |
| Workspace | `/var/jenkins_home/workspace/ai-devops-platform-ci` |
| SCM | Git, origin repository above |
| Branch | `feature/m3-jenkins-cicd` |
| Script path | `Jenkinsfile` |
| Trigger verified | Manual build request |

The Docker socket source is the resolved Desktop proxy path reported by inspection, not a Windows filesystem path to copy into a setup command. Jenkins uses the host Docker engine, not a nested daemon. Preserve the existing Jenkins home and stopped older controller; do not run two controllers against the same volume. A complete backup/restore demonstration is not established by the available Laxmi evidence. Do not assume the other member's backup applies here.

## 4. Application and CI contract

| Setting | Value |
|---|---|
| Reference workload | Flask (`app/main.py`) |
| Home endpoint | `GET /` |
| Health endpoint | `GET /health` |
| Container base image | `python:3.13-slim` |
| Runtime APP_ENV | `development` by default |
| Runtime APP_PORT | `5000` by default |
| Health-check target | `http://localhost:5000/health` |
| Test inputs | `app/`, `tests/`, `requirements.txt`, `pytest.ini` |
| Test assertion | HTTP 200 and JSON `status` equal to `healthy` |
| Dependency declaration | Flask, pytest, python-dotenv (unpinned) |

| Jenkins parameter | Default | Supported choices/scope |
|---|---|---|
| TEST_IMAGE | `python:3.13-slim` | Python 3.13 or 3.12 slim |
| IMAGE_NAME | `ai-devops-platform` | Restricted local image name |
| DOCKERFILE_PATH | `Dockerfile` | Existing relative file resolving within workspace |
| APP_ENV | `development` | `development` or `testing` |

The environment parameter affects the temporary test container, not the final image runtime defaults. The selected test image does not alter the application base image. The test does not assert the returned environment field. Python 3.12 and alternate Dockerfile selection have not been independently verified.

## 5. Read-only environment verification

Run from the project root when refreshing this record. These commands do not install or rebuild anything.

```powershell
git remote -v
git status
python --version
python -m pytest --version
docker version
docker buildx ls
docker exec jenkins java -jar /usr/share/jenkins/jenkins.war --version
docker exec jenkins java -version
docker exec jenkins docker --version
docker exec jenkins docker buildx version
docker exec jenkins id
docker inspect jenkins --format '{{json .Mounts}}'
docker inspect jenkins --format '{{json .HostConfig.PortBindings}}'
docker inspect jenkins --format '{{json .HostConfig.RestartPolicy}}'
docker ps --filter 'name=jenkins'
```

## 6. Security and maintenance boundaries

- Root Jenkins with a writable Docker socket is a trusted academic lab setup, not production isolation. Restrict access to trusted users and networks.
- Current published ports are not loopback-only. A local-only binding is a proposed fresh-install improvement; do not replace the working controller solely to match the guide.
- Do not commit `.env`, credentials, Jenkins home archives or private logs. The example environment file is non-secret.
- Keep M2 and M3 images and unrelated containers intact. Do not prune resources during documentation work.
- Record subsequent tool upgrades, configuration changes and independently verified backup/restore details here.

## 7. Related documentation

- [Common README](../README.md)
- [Project overview](project-overview.md)
- [Architecture](architecture.md)
- [Jenkins guide](jenkins-cicd.md)
- [Individual verification results](verification-results.md)

## 8. M4 environment update (14 December 2026)

The earlier M3 version table remains a historical record. M4 observed versions:

| Item | Actual value |
|---|---|
| Windows build | 10.0.19045.6466 |
| Terraform | 1.14.8, windows_amd64 |
| Docker provider | 3.6.2 |
| Docker Desktop | 4.102.0 (247973) |
| Docker client and engine | 29.10.1, API 1.57 |
| Docker context | desktop-linux |
| Docker endpoint | npipe:////./pipe/dockerDesktopLinuxEngine |
| WSL | 3.0.3.0, kernel 6.18.54.1-1 |
| Ubuntu distribution | Ubuntu 24.04.1 LTS, WSL 2 |
| Ubuntu user | ubuntu |
| Ubuntu Python | 3.12.3 |
| Ansible Core | 2.20.12 via pipx |
| Jinja / PyYAML | 3.1.6 / 6.0.4 |
| Windows Python / pytest | 3.13.13 / 9.1.1 |
| M4 branch | feature/m4-infrastructure-automation |
| M4 base | 22f2aee (M3 closure documentation PR #9) |
| Application image | ai-devops-platform:ci-18 |
| Image ID | sha256:c8fb6612792ca613e98e36a2ab108c7964a0289a83f26419615022892ddd5d51 |
| Git revision | d6f02a9749d14e66e42595329dd602b42b6814f7 |
| Network | ai-devops-m4-network |
| Container | ai-devops-platform-m4 |
| Application URL | http://127.0.0.1:5001 |
| Container port / environment | 5000 / development |
| Restart policy | unless-stopped |
| Health wait timeout | 120 seconds |
| Operational directory | /home/ubuntu/.ai-devops-platform/m4 (0700) |
| Operational file | platform.json (0600, ubuntu) |

Both Ubuntu and docker-desktop distributions were running under WSL 2. The Ansible version command outside the project reported no active config; the runner explicitly sets the repository config. The DSA cryptography deprecation warning was nonfatal. Online Terraform initialization ultimately succeeded; the prepared offline mirror was not needed. Do not copy these values into the other member's profile. See [M4 guide](infrastructure-automation.md).

## 9. M5 environment update (14 December 2026)

| Setting | Observed value |
|---|---|
| Windows PowerShell | 5.1.19041.6456 |
| Docker Desktop / Engine | 4.102.0 / 29.10.1 |
| Docker context | desktop-linux |
| Kubernetes context / node | docker-desktop |
| Cluster | kubeadm single node, Kubernetes v1.36.1 |
| M5 branch / parent | feature/m5-kubernetes-deployment / c10eae2 |
| Namespace / Deployment / Service | ai-devops-platform |
| ConfigMap / container | platform-config / platform |
| Image | ai-devops-platform:ci-18 |
| Image ID | sha256:c8fb6612792ca613e98e36a2ab108c7964a0289a83f26419615022892ddd5d51 |
| Original image source revision | d6f02a9749d14e66e42595329dd602b42b6814f7 |
| Container port / environment | 5000 / development |
| M5 host URL | http://127.0.0.1:5002 (active port forwarding required) |
| M4 host URL | http://127.0.0.1:5001 |
| Diff utility | C:\Program Files\Git\usr\bin\diff.exe |

The M4 deployment was healthy at the 14 December technical acceptance. Jenkins was stopped during M5 work; the existing image was reused. The earlier Minikube profile was preserved. No new Jenkins build is required for documentation. See [M5 guide](kubernetes-deployment.md).

## 10. M5 merged implementation baseline (18 December 2026)

| Setting | Verified value |
|---|---|
| Implementation PR | [#12](https://github.com/LaxmiSolanki/AI-DevOps-Platform-Laxmi/pull/12), merged |
| Feature commit | `36806d0e7cbfe9852b24ae1034db463898c3ba92` |
| Implementation main commit | `bbff931ad3ea87b38e5e86b6bcff764ad37d41fd` |
| Previous main baseline | `c10eae25e22e2703f36da28f21602148229d643d` |
| Final acceptance time | 2026-12-18 22:15:26 +05:30 |
| Image | `ai-devops-platform:ci-18` |
| Service ClusterIP | 10.106.48.114 |
| Ready Pods / endpoints | 2 / 2 |
| M4 container ID | `ab826dc309e40d40dbf9b90b7361b431b27d83d44e397cb8305e3390a4339325` |

Both host health endpoints returned development/healthy at acceptance. Port forwarding is temporary. The implementation main revision above is the tested source baseline, not the future closure-documentation revision. See [verification results](verification-results.md) for individual acceptance and limitations.

---

## M5 common reconciliation — current environment (19 December 2026)

### Environment and runtime

| Item | Accepted value |
|---|---|
| Docker Desktop | 4.102.0 |
| Docker Engine | 29.10.1 |
| Kubernetes | v1.36.1 |
| Docker context | `desktop-linux` |
| Kubernetes context | `docker-desktop` |
| Namespace | `ai-devops` |
| Deployment / container | `ai-devops-platform` / `application` |
| Service | `ai-devops-platform-service` |
| ConfigMap / Secret | `ai-devops-platform-config` / `ai-devops-platform-secret` |
| Ready replicas / endpoints | 2 / 2 |
| Environment / application port | development / 5000 |
| M4 host port / temporary M5 host port | 5001 / 5002 |
| Generated overlay | `kubernetes/overlays/local-runtime` |

### Image and Git identity

- Image: `ai-devops-platform:ci-18`.
- Image ID: `sha256:c8fb6612792ca613e98e36a2ab108c7964a0289a83f26419615022892ddd5d51`.
- Reconciliation branch: `feature/m5-common-reconciliation`.
- Pre-commit baseline: `186ad211f359d5d4409ed8b0f473f364905dc36e` (not a final reconciliation commit).

### Evidence and security boundaries

Local reconciliation evidence is retained outside Git under `M5-Common-Reconciliation-Evidence`; acceptance reference: `R7I-20261219-214740-711`. Actual Secret values, generated runtime manifests, kubeconfig and Terraform state must not be published. M4 and M5 remain independent. Host access is temporary and loopback-only. Current procedures are in [Kubernetes deployment](kubernetes-deployment.md). Earlier sections are historical, including old replica counts, namespace names and script names. Documentation acceptance, team equivalence and Git closure remain pending.
