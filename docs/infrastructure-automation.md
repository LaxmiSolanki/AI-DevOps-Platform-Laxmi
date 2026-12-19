# Milestone 4 — Infrastructure Automation

AI DevOps Platform — Common implementation and operating guide for Laxmi Solanki and Upasana Parmar.

**Shared documentation:** Maintain identical content in both repositories. The tracked implementation files are authoritative. Consult [environment profile](environment-profile.md) for individual settings and [verification results](verification-results.md) for actual results and milestone closure status. The reference M4 workflow was exercised on 13 December 2026; each member must independently verify their installation.

## 1. Purpose and scope

M4 introduces local infrastructure as code (IaC), configuration management and operator-approved deployment and recovery. Terraform manages a dedicated Docker bridge network and application container. Ansible generates a private operational configuration manifest and verifies the deployment. The application remains the Flask reference workload from M1–M3. The M3 Jenkins pipeline produces the local application image; it does not trigger M4 automatically.

M4 is not a cloud deployment, Kubernetes implementation, continuous monitoring service or autonomous AI remediation system.

## 2. Architecture and ownership

```mermaid
flowchart TD
    A[GitHub source] --> B[Jenkins CI tests and image build]
    B --> C[Local versioned application image]
    U[Operator] --> P[PowerShell deployment script]
    P --> T[Terraform plan and approved apply]
    C --> T
    T --> N[Dedicated Docker bridge network]
    T --> D[Application container]
    N --> D
    T --> E[Terraform outputs to JSON variables]
    E --> S[WSL Bash automation]
    S --> R[Ansible environment setup]
    R --> V[Ansible platform verification]
    D --> V
    V --> F[Final Terraform plan and HTTP health check]
```

Text equivalent: M3 produces a local image; the operator invokes M4; Terraform provisions resources; Terraform outputs become Ansible inputs; Ansible creates the operational manifest and verifies Docker and HTTP state; a final Terraform plan checks consistency.

| Component | Responsibility |
|---|---|
| Jenkins | Test and build the application image; attach Git revision metadata |
| Terraform | Network, container, runtime environment, ports and restart policy |
| Ansible | Operational manifest, ownership, permissions and deployment assertions |
| PowerShell | Coordinate Terraform, variable export, WSL and final verification |
| Bash | Validate exported inputs and execute Ansible in Ubuntu |
| Docker Desktop | Shared Linux engine accessed by Windows and WSL |

Do not use Ansible to independently create or replace the Terraform-managed container or network. The manifest is not a Flask runtime configuration file.

## 3. Prerequisites

- Completed M1–M3 foundation and an existing successful CI image in the local Docker engine.
- Windows PowerShell, Git, VS Code, Docker Desktop in Linux container mode, WSL2 with Ubuntu and a non-root Linux user.
- Terraform >= 1.6.0 and < 2.0.0, with the locked `kreuzwerker/docker` provider 3.6.2.
- Ubuntu Python 3, `pipx`, and Ansible Core (reference version 2.20.12).
- Docker Desktop WSL integration enabled for the selected Ubuntu distribution. Windows and WSL must access the same engine.
- Available loopback host port (default 5001). Preserve Jenkins and earlier milestone resources.

From the repository root in PowerShell:

```powershell
git branch --show-current
terraform version
docker context show
docker info --format '{{.OSType}}'
wsl -l -v
python -m pytest -q
```

The Docker OS must be `linux`. Select the actual WSL distribution name from the list; examples below use `Ubuntu`. Activate the existing Python virtual environment before pytest.

For a new Ubuntu control environment, use a normal Linux account with sudo access. Install Ansible in an isolated pipx environment rather than modifying system Python:

```bash
sudo apt update
sudo apt install -y python3 pipx
pipx ensurepath
export PATH="$HOME/.local/bin:$PATH"
pipx install --python /usr/bin/python3 'ansible-core==2.20.12'
ansible --version
docker info --format '{{.OSType}}'
ansible localhost -i localhost, -c local -m ping
```

Do not reinstall working tools unnecessarily. Record installed versions in the individual environment profile. Do not enable unauthenticated Docker TCP access.

## 4. Repository layout

```text
infrastructure/
  terraform/
    versions.tf
    providers.tf
    variables.tf
    main.tf
    outputs.tf
    terraform.tfvars.example
    .terraform.lock.hcl
  ansible/
    ansible.cfg
    inventory.yml
    group_vars/all.yml
    environment-setup.yml
    platform-verify.yml
    playbook.yml
    roles/
      environment_setup/
        defaults/main.yml
        tasks/main.yml
        templates/platform.json.j2
      platform_verify/
        defaults/main.yml
        tasks/main.yml
  scripts/
    export-ansible-vars.ps1
    run-ansible.sh
    deploy-platform.ps1
  evidence/                 # generated; Git ignored
```

`terraform.tfvars`, state, state backups, saved plans and `.terraform/` are local generated/configuration files and must not be committed. Track the provider lock file and the example variables file. Exclude `infrastructure/` from the application Docker build context through `.dockerignore`.

## 5. Terraform configuration

Terraform declares desired infrastructure in HCL. `versions.tf` constrains Terraform and pins the provider; `providers.tf` configures the Docker endpoint; `variables.tf` defines configurable inputs and validations; `main.tf` defines resources and the image data source; `outputs.tf` publishes the integration contract.

| Input | Default or selection | Constraint |
|---|---|---|
| docker_host | Select local Docker endpoint | Nonempty |
| app_image | Existing local CI image tag | Nonempty; image must exist |
| network_name | ai-devops-m4-network | Valid lowercase resource name |
| container_name | ai-devops-platform-m4 | Valid lowercase resource name |
| host_port | 5001 | Integer 1024–65535 |
| app_env | development | development or testing |
| restart_policy | unless-stopped | no, always or unless-stopped |
| health_wait_timeout | 120 | Integer 30–300 seconds |

The application listens on container port 5000, with host publication restricted to `127.0.0.1`. Terraform configures `APP_ENV`, `APP_PORT`, project/milestone/management labels, network membership and health waiting. The image health check is inherited from the image. The image is a data source, not a Terraform-owned image resource. The current application has no persistent mounts; do not assume future stateful workloads can be destroyed safely.

## 6. Select the application artifact and local variables

From PowerShell at the project root:

```powershell
docker image ls ai-devops-platform
$ImageTag = Read-Host 'Enter the verified local CI image tag (including repository name)'
$Image = (docker image inspect $ImageTag | Out-String | ConvertFrom-Json)[0]
$Image.Id
$Image.Config.Labels.'org.opencontainers.image.revision'
$Image.Config.Healthcheck
docker context inspect (docker context show) --format '{{.Endpoints.docker.Host}}'
```

Select an image with a nonempty Git revision label, correct application contract and successful CI evidence. If inspection fails, stop and resolve the image selection. Image tags can be mutable; record and verify the resolved image ID.

Create the local variables file only if it does not already exist:

```powershell
if (-not (Test-Path infrastructure/terraform/terraform.tfvars)) {
    Copy-Item infrastructure/terraform/terraform.tfvars.example infrastructure/terraform/terraform.tfvars
}
code infrastructure/terraform/terraform.tfvars
```

Edit the file (not the terminal) using the verified endpoint and image tag. A common Windows Docker Desktop endpoint is `npipe:////./pipe/dockerDesktopLinuxEngine`; verify locally. Replace the example image placeholder with the selected tag. Review all other inputs. Do not change the default container port or expose the application on all interfaces.

## 7. Initialize, validate and plan

```powershell
terraform "-chdir=infrastructure/terraform" init -input=false -lockfile=readonly
terraform "-chdir=infrastructure/terraform" fmt -check
terraform "-chdir=infrastructure/terraform" validate
terraform "-chdir=infrastructure/terraform" plan -input=false -detailed-exitcode "-out=m4-review.tfplan"
"Plan exit code: $LASTEXITCODE"
```

Check each command's result before continuing. Exit code 0 means no proposed changes, 2 means changes are proposed, and 1 means an error. For the first implementation, the lock file is generated during initialization and then reviewed and tracked; existing installations should reuse it. Never bypass TLS or checksum verification to resolve download problems. A trusted local filesystem provider mirror with a matching lock file is an optional installation workaround; the unified script's normal init may require an appropriate local Terraform CLI installation configuration when working offline.

Review a saved plan with `terraform "-chdir=infrastructure/terraform" show m4-review.tfplan`. Plans and state may contain sensitive values even when normal output masks them. Terraform provider refresh can have side effects: during the stopped-container experiment, the stopped container disappeared during the planning interval. Do not assume all provider planning operations are read-only.

## 8. Ansible configuration and roles

Ansible runs locally in Ubuntu through WSL, using the `local_platform` inventory group and `/usr/bin/python3`. No SSH target or privilege escalation is required. Use the trusted repository configuration explicitly on Windows-mounted paths because automatic discovery may ignore a world-writable directory.

The `environment_setup` role validates the control environment and input values, creates `$HOME/.ai-devops-platform/m4` with mode 0700, renders `platform.json` with mode 0600, and checks ownership, JSON validity and expected values. The file contains operational metadata, not application secrets or actual Flask runtime settings.

The `platform_verify` role checks Docker Linux connectivity, running state, management labels, runtime variables, restart policy, image identity and Git revision, network membership, loopback binding, Docker health, home response, HTTP health and expected environment. When enabled, identity assertions compare container, network and image IDs with Terraform outputs. Success is reported only after these assertions pass.

`environment-setup.yml` and `platform-verify.yml` support standalone execution. `playbook.yml` runs both roles and supports `setup` and `verify` tags.

## 9. Terraform-to-Ansible integration

`export-ansible-vars.ps1` reads Terraform JSON outputs and validates required values before writing `infrastructure/evidence/m4-ansible-vars.json` as UTF-8 without BOM. The integration contract contains 14 variables:

| Terraform output | Ansible variable |
|---|---|
| container_name | platform_container_name |
| network_name | platform_network_name |
| application_host | platform_host |
| application_host_port | platform_host_port |
| application_container_port | platform_container_port |
| application_environment | platform_expected_environment |
| application_restart_policy | platform_expected_restart_policy |
| application_url | platform_base_url |
| health_url | platform_health_url |
| application_image | platform_expected_image_tag |
| application_image_id | platform_expected_image_id |
| container_id | platform_expected_container_id |
| network_id | platform_expected_network_id |
| Constant true | platform_verify_terraform_identity |

`run-ansible.sh` validates the JSON keys, types, identifiers, port ranges and URL consistency, checks Linux Docker access, performs syntax validation and runs the integrated playbook. It uses Bash strict mode and pipefail to preserve execution failure status. Invoke it with Bash; save shell scripts with LF line endings and UTF-8 without BOM. Its generated execution log is overwritten on subsequent runs, so copy relevant logs to distinct evidence files.

## 10. Unified deployment

From Windows PowerShell at the project root, with the actual distribution name:

```powershell
& ".\infrastructure\scripts\deploy-platform.ps1" -WslDistribution Ubuntu -PlanOnly
"Plan-only script exit code: $LASTEXITCODE"
```

Plan-only validates prerequisites and generates a Terraform plan; it does not apply the plan or run Ansible. For normal deployment:

```powershell
& ".\infrastructure\scripts\deploy-platform.ps1" -WslDistribution Ubuntu
"Deployment exit code: $LASTEXITCODE"
```

The script initializes Terraform, checks formatting and validity, generates a saved plan, requests exact `APPLY` approval when changes are required, exports dynamic variables, executes Ansible through WSL, and checks the final plan and HTTP health. Inspect every proposed change before approval. Decline unexpected additions, replacements or deletions. A no-change plan skips apply. Expected script exit codes: 0 success, 1 failure, 3 declined approval (the decline path requires independent verification).

Initial provisioning should add only the dedicated container and network. A repeated healthy deployment should report Terraform plan exit code 0, Ansible `ok=38 changed=0 failed=0 skipped=0` with other failure counters zero, and deployment exit code 0. A first manifest creation or a legitimate configuration change can produce nonzero Ansible changes.

## 11. Verification and parameterization

```powershell
terraform "-chdir=infrastructure/terraform" state list
terraform "-chdir=infrastructure/terraform" plan -detailed-exitcode
"Terraform plan exit code: $LASTEXITCODE"
$Vars = Get-Content infrastructure/evidence/m4-ansible-vars.json -Raw | ConvertFrom-Json
Invoke-RestMethod -Uri $Vars.platform_health_url -TimeoutSec 5
docker inspect $Vars.platform_container_name --format '{{.State.Health.Status}}'
Get-Content infrastructure/evidence/m4-ansible-automation.log -Tail 5
python -m pytest -q
```

Expected state addresses: `data.docker_image.application`, `docker_container.application`, `docker_network.platform_network`. Expected health is `healthy` and the environment matches the local variables file. The reference workload home response is `AI DevOps Platform is running`. Verify the published loopback port and image/Git revision metadata as well.

To test parameterization, generate a reviewed plan with `-var=app_env=testing`, apply only the expected application change, verify the health response, then generate and apply a plan restoring the local development configuration. Refresh exported variables and run integrated verification after each applied change. Environment changes may replace the container. Invalid port, environment and resource-name inputs should be rejected during planning; never apply invalid test inputs. Record results individually.

## 12. Controlled failure and recovery experiments

Perform these only on the dedicated local M4 test infrastructure, with no concurrent deployments. Capture healthy baseline IDs, configuration checksum, file modification time, image revision, HTTP health and unrelated resource inventories before changes. Restore and verify healthy state between experiments. Examples use the default resource names and port; adapt to the actual configuration. Do not execute destructive experiments on production or stateful workloads.

### 12.1 Incorrect expected identity

From Ubuntu in `infrastructure/ansible`:

```bash
export ANSIBLE_CONFIG="$PWD/ansible.cfg"
ansible-playbook playbook.yml --tags verify \
  --extra-vars '@../evidence/m4-ansible-vars.json' \
  --extra-vars 'platform_expected_container_id=invalid-test-container-id'
```

Expected: identity assertion fails (exit 2), with no premature success summary. Run again without the invalid override to recover verification. No Docker resource is modified.

### 12.2 Application outage and recovery

From PowerShell, stop only the M4 container using `docker stop ai-devops-platform-m4`. Verify it is stopped and the health endpoint fails. Run the Ansible verification tag with the normal generated variables in Ubuntu; expect a failed running-state assertion. Return to PowerShell and generate a saved Terraform plan with detailed exit code. In the reference experiment the stopped container disappeared during Terraform refresh and the plan proposed creation of only the application container. The exact internal removal mechanism was not independently established. Do not assume all provider versions behave identically.

If the original container is absent and the plan proposes only its creation, run the unified deployment and approve the reviewed plan. If it is still present, inspect actual state and select an appropriate recovery action; do not blindly create a conflicting container. Verify updated container ID, retained image and network IDs, restored health, and final plan exit code 0.

### 12.3 Operational configuration drift

In Ubuntu, capture SHA-256 of `$HOME/.ai-devops-platform/m4/platform.json`. Back up the file privately before editing. Change only `application.expected_environment` from `development` to `testing` in the generated JSON; do not change Terraform or source templates. Run:

```bash
export ANSIBLE_CONFIG="$PWD/ansible.cfg"
ansible-playbook playbook.yml --tags setup \
  --extra-vars '@../evidence/m4-ansible-vars.json' --check --diff
```

Check mode should show a predicted template correction. The later content assertion can fail (exit 2) because the actual file remains drifted. Verify the file is unchanged by check mode. Run the same command without `--check --diff`; expect one corrective change, original checksum restored and mode 0600. Repeat full automation; expect zero changes. The running application's environment is not changed by this experiment. Do not expose configuration diffs containing secrets.

### 12.4 Infrastructure restart policy drift

From PowerShell, with a healthy container and desired policy `unless-stopped`:

```powershell
docker update --restart=no ai-devops-platform-m4
```

Verify the actual policy is `no`, and application remains healthy. Run Ansible verification in Ubuntu with the generated variables; expect a restart-policy assertion failure. In PowerShell, create and review a fresh Terraform plan. The reference provider proposed one in-place update (`no` to `unless-stopped`). Run unified deployment and approve only this expected change. Verify container, network, image and configuration identities remain unchanged and final health is restored/healthy. If cancelling, restore the policy with `docker update --restart=unless-stopped ai-devops-platform-m4` and verify again.

### 12.5 Infrastructure reproducibility

This test intentionally discards the dedicated container writable layer and logs. Confirm no persistent mounts, no unrelated network members, and exactly two managed resources before proceeding. Save unrelated container/network IDs, image entries and volume names for comparison. From PowerShell:

```powershell
terraform "-chdir=infrastructure/terraform" state list
docker inspect ai-devops-platform-m4 --format '{{json .Mounts}}'
docker network inspect ai-devops-m4-network --format '{{json .Containers}}'
terraform "-chdir=infrastructure/terraform" plan -destroy "-out=m4-reproducibility-destroy.tfplan" -detailed-exitcode
terraform "-chdir=infrastructure/terraform" show m4-reproducibility-destroy.tfplan
```

Stop if any resource other than the dedicated container and network is scheduled for deletion. The image data source must not delete the image. Only after review and when ready to recreate, apply the exact saved plan:

```powershell
terraform "-chdir=infrastructure/terraform" apply m4-reproducibility-destroy.tfplan
```

Expect two destroyed resources, absent container/network, unavailable application and retained image. Preserve state and the lock file. Run unified deployment and approve only creation of the two dedicated resources. Verify new container and network IDs, preserved image and application contract, regenerated identity variables, unchanged unrelated resource inventories, healthy endpoints and final no-change plan. A subsequent deployment should make no further changes. This demonstrates reproducibility with installed prerequisites and an existing local image, not a clean-machine installation.

## 13. Evidence, security and Git workflow

Record actual results in the individual verification document; keep raw logs and JSON files under ignored `infrastructure/evidence/`. Record command exit codes immediately and compare baseline and final IDs rather than relying only on resource names. Use `git check-ignore -v` to verify local file protection. Do not publish raw state, plans, secrets, local credentials or unreviewed logs.

Use the milestone feature branch, review `git status --short`, run Terraform validation, Ansible verification, pytest and `git diff --check`. Stage only intended source, example configuration, lock file and documentation. Review the staged diff and ensure no state, local variables or evidence is tracked. Commit, push the feature branch and open a Pull Request to the repository's main branch. Review checks before merge. Record each member's actual commit and PR separately. Do not delete a branch referenced by an existing Jenkins job without updating and verifying the job first.

Docker socket and local engine access are highly privileged. Restrict execution to trusted users. Do not enable insecure Docker TCP access, prune unrelated resources, delete Jenkins volumes, manually edit Terraform state or run concurrent orchestration against the same state. Local state and plan files need access controls and backups appropriate to their sensitivity. The operational manifest's Linux permissions do not protect raw evidence on a Windows-mounted filesystem. Do not store secrets in it.

## 14. Current limitations and future work

- Local Docker Desktop and WSL workflow; cloud deployment remains future scope; M5 is a separate local Kubernetes implementation.
- Existing CI image and installed prerequisites required; no registry publishing or automatic Jenkins-to-M4 trigger.
- Operator-approved recovery, not autonomous self-healing; no continuous failure detection, automatic rollback or AI decision engine.
- Provider-specific refresh behavior observed during outage planning; plan-only does not guarantee zero provider side effects.
- Ansible check mode may fail a post-template assertion because the file is not actually rewritten. Normal recovery is independently verified.
- Local state, mutable image tags, no orchestration-wide concurrency lock and no production-grade secret management; shared remote state, immutable artifacts and stronger isolation are future improvements.
- Reference Ansible execution emitted a nonblocking cryptography DSA deprecation warning; dependency maintenance remains necessary.
- M5 adds a separate Kubernetes deployment; future M6 adds observability, M7 AI analysis, M8 integrated failure simulation/recovery and M9 end-to-end validation.

## 15. Milestone verification checklist

- [ ] Tool versions and Docker/WSL connectivity verified.
- [ ] Terraform initialization, formatting, validation and provider lock verified.
- [ ] Application image provenance and input validation verified.
- [ ] Dedicated network/container, loopback ports and HTTP health verified.
- [ ] Ansible setup, ownership, permissions, identity assertions and idempotency verified.
- [ ] Plan-only and full unified deployment verified.
- [ ] Controlled outage, configuration drift, infrastructure drift and reproducibility verified.
- [ ] Final healthy no-change deployment and pytest verified.
- [ ] Common documentation aligned; individual evidence recorded and protected.
- [ ] Git staged review, commit, PR and merge recorded individually.

## 16. Related documentation

- [README](../README.md)
- [Architecture](architecture.md)
- [Project overview](project-overview.md)
- [Jenkins CI/CD](jenkins-cicd.md)
- [Individual environment profile](environment-profile.md)
- [Individual verification results](verification-results.md)
- [Terraform source](../infrastructure/terraform/)
- [Ansible source](../infrastructure/ansible/)
- [Automation scripts](../infrastructure/scripts/)

## 17. Alternative provider installation

If repeated registry/GitHub connectivity errors prevent initialization, a trusted same-platform provider package and original dependency lock can be used with a filesystem mirror. Preserve all four unpacked package files under `registry.terraform.io/kreuzwerker/docker/3.6.2/windows_amd64` inside a directory outside the repository. Compare SHA256 hashes against the trusted source, copy the original lock, and use:

```powershell
$Mirror = Read-Host 'Enter absolute path to provider mirror root'
terraform "-chdir=infrastructure/terraform" init "-plugin-dir=$Mirror" -lockfile=readonly
```

The unified script does not pass `-plugin-dir`; if offline operation is required across subsequent init calls, configure a suitable persistent provider installation mirror and verify the full workflow separately. Do not disable TLS or delete the mirror while Terraform may link to it.


## 18. M4 and M5 coexistence

M4 remains Terraform-managed Docker infrastructure on its configured host port (reference 5001). M5 runs independently in `ai-devops` with temporary loopback port-forward 5002. Preserve M4 state, container identity and health during M5 operations. The M4 `infrastructure/scripts/deploy-platform.ps1` is not replaced by M5 automation. See [M5 guide](kubernetes-deployment.md).
