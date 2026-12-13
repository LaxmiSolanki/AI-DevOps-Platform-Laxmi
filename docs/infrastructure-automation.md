# Milestone 4 — Infrastructure Automation

Shared implementation guide for Laxmi Solanki and Upasana Parmar. Baseline: 14 December 2026. Individual environment and observed results belong in [environment profile](environment-profile.md) and [verification results](verification-results.md). The implementation files in each repository are authoritative. M4 provides local deployment automation, not Jenkins-triggered CD or cloud infrastructure.

## 1. Objectives and prerequisites

Reuse a successful M3 image without rebuilding it, provision a dedicated Docker network and application container declaratively, separate local inputs from shared source, generate operational configuration, validate the running deployment, and demonstrate controlled recovery and reproducibility. Use Windows PowerShell, Docker Desktop in Linux mode, Terraform >= 1.6 and < 2.0, Docker provider 3.6.2, WSL 2 Ubuntu, Python 3 and Ansible Core. The observed Laxmi Ansible version is 2.20.12; verify compatibility on your own host. Start Docker Desktop and enable integration with your Ubuntu distribution. Use a regular Ubuntu user, not root. Preserve previous milestone resources and check the branch before editing. The host and WSL must see the same Docker engine and be able to reach the loopback application URL.

## 2. Architecture and ownership

```mermaid
flowchart TD
    J[Jenkins local CI image] --> T[Terraform image lookup]
    P[PowerShell orchestrator] --> T
    T --> D[Docker bridge network and app container]
    D --> O[13 Terraform outputs]
    O --> E[14 Ansible variables in JSON]
    E --> A[Ansible in WSL Ubuntu]
    A --> C[Private operational JSON]
    A --> V[Docker identities and HTTP checks]
    V --> F[Final Terraform plan and Windows health check]
```

Terraform owns the two Docker resources; the existing image is a data source, not a managed image. Ansible owns the operational JSON and inspects Docker and HTTP without creating or deleting the Terraform resources. PowerShell coordinates the stages and stops on errors. The two members use separate local environments.

## 3. Source layout

| Path | Responsibility |
|---|---|
| [versions.tf](../infrastructure/terraform/versions.tf) | CLI constraint and exact provider version |
| [providers.tf](../infrastructure/terraform/providers.tf) | Docker endpoint |
| [variables.tf](../infrastructure/terraform/variables.tf) | Eight validated inputs |
| [main.tf](../infrastructure/terraform/main.tf) | Network, image lookup and container |
| [outputs.tf](../infrastructure/terraform/outputs.tf) | Thirteen output values |
| [terraform.tfvars.example](../infrastructure/terraform/terraform.tfvars.example) | Local input template |
| [dependency lock](../infrastructure/terraform/.terraform.lock.hcl) | Provider versions and checksums |
| [ansible.cfg](../infrastructure/ansible/ansible.cfg) and [inventory](../infrastructure/ansible/inventory.yml) | Local inventory, role path, Python and non-privileged execution |
| [group variables](../infrastructure/ansible/group_vars/all.yml) | Shared operational defaults |
| [environment setup](../infrastructure/ansible/environment-setup.yml), [platform verification](../infrastructure/ansible/platform-verify.yml), [combined playbook](../infrastructure/ansible/playbook.yml) | Standalone and combined role execution |
| [environment role](../infrastructure/ansible/roles/environment_setup/tasks/main.yml) | Generate and validate private configuration |
| [Jinja template](../infrastructure/ansible/roles/environment_setup/templates/platform.json.j2) | Operational JSON structure |
| [verification role](../infrastructure/ansible/roles/platform_verify/tasks/main.yml) | Inspect Docker and HTTP contracts |
| [deploy-platform.ps1](../infrastructure/scripts/deploy-platform.ps1) | Unified deployment |
| [export-ansible-vars.ps1](../infrastructure/scripts/export-ansible-vars.ps1) | Output transformation |
| [run-ansible.sh](../infrastructure/scripts/run-ansible.sh) | Variable validation, syntax check, execution and log |

## 4. Environment preparation

From the repository root in PowerShell:

```powershell
git branch --show-current
terraform version
docker version
docker context show
docker context inspect desktop-linux --format '{{.Endpoints.docker.Host}}'
wsl -l -v
wsl.exe -d Ubuntu --exec id -u
wsl.exe -d Ubuntu --exec docker info --format '{{.OSType}}'
python -m pytest -v
```

The expected engine is Linux; Ubuntu must be WSL 2 and the UID must not be zero. Use the actual distribution name. In Ubuntu, if Ansible is missing, install via pipx (fresh setup only):

```bash
sudo apt update
sudo apt install -y pipx python3
pipx ensurepath
export PATH="$HOME/.local/bin:$PATH"
pipx install ansible-core==2.20.12
ansible --version
```

Do not reinstall a functioning environment. Use the observed compatible version for the project. The repository scripts prepend `$HOME/.local/bin` to PATH. Ansible uses `/usr/bin/python3` for local tasks. Keep shell scripts LF-terminated; use Bash explicitly from WSL.

## 5. Select image and configure Terraform

```powershell
docker images ai-devops-platform
$ImageTag = Read-Host 'Enter verified successful Jenkins image tag'
$Image = (docker image inspect $ImageTag | Out-String | ConvertFrom-Json)[0]
$Image.Id
$Image.Config.Labels.'org.opencontainers.image.revision'
$Image.Config.Healthcheck
$Image.Config.Env
```

Check the image exists, is compatible with the engine, has a nonempty Git revision label matching the original checkout and the port-5000 health check. Use the member's own tag, not another member's build number. Check name and host port availability before first deployment. Do not remove existing resources to clear a conflict without identifying their owner.

Copy the template only when no local inputs exist:

```powershell
if (-not (Test-Path infrastructure/terraform/terraform.tfvars)) {
    Copy-Item infrastructure/terraform/terraform.tfvars.example infrastructure/terraform/terraform.tfvars
}
code infrastructure/terraform/terraform.tfvars
```

Replace `ci-REPLACE_ME` with the verified image tag and confirm the Docker endpoint.

| Input | Default or example | Validation |
|---|---|---|
| docker_host | npipe:////./pipe/dockerDesktopLinuxEngine | Nonempty string |
| app_image | ai-devops-platform:ci-REPLACE_ME | Nonempty; existing image required at plan time |
| network_name | ai-devops-m4-network | Lowercase alphanumeric first, then lowercase letters, digits, underscore, dot or hyphen |
| container_name | ai-devops-platform-m4 | Same naming pattern |
| host_port | 5001 | Integer 1024–65535 |
| app_env | development | development or testing |
| restart_policy | unless-stopped | no, always or unless-stopped |
| health_wait_timeout | 120 | Integer 30–300 seconds |

The container listens on 5000, with published TCP port bound to 127.0.0.1. Management labels identify project, milestone and Terraform ownership. Terraform waits for container readiness using the image health check; restart policy is not an unhealthy-container remediation mechanism.

## 6. Initialize and deploy

```powershell
terraform "-chdir=infrastructure/terraform" init -lockfile=readonly
terraform "-chdir=infrastructure/terraform" fmt -check
terraform "-chdir=infrastructure/terraform" validate
terraform "-chdir=infrastructure/terraform" providers
.\infrastructure\scripts\deploy-platform.ps1 -WslDistribution Ubuntu -PlanOnly
```

The committed lock file is required. An initial authoring installation can generate it using `terraform init`; do not upgrade or manually edit it during ordinary deployment. Plan-only exits 0 on a successful plan without applying or executing Ansible. Inspect the plan; on a fresh deployment expect two additions and no other changes. Then execute separately:

```powershell
.\infrastructure\scripts\deploy-platform.ps1 -WslDistribution Ubuntu
```

When prompted, type exactly `APPLY` and press Enter only after reviewing the plan. Wait for the normal PowerShell prompt before entering another command. The script exits 3 on cancellation, 1 on caught failure, and 0 on success. A Terraform detailed plan exit of 2 means changes are needed, not failure; 1 means error and 0 means no changes. The script skips apply when no changes are required, but still exports and verifies.

| Stage | Action |
|---|---|
| 1 | Initialize with readonly lock file |
| 2 | Formatting and configuration validation |
| 3 | Generate saved `m4-deployment.tfplan` and show changes |
| 4 | Review/approval and apply, or skip if unchanged |
| 5 | Export Terraform outputs |
| 6 | Run Ansible via WSL |
| 7 | Require final no-change plan and Windows HTTP health |

The script also validates prerequisites before stage 1. It replaces the previous deployment plan. Do not run concurrent deployments. On a failed run, inspect state and logs before retrying; no automatic rollback is implemented.

### Alternative provider installation

If repeated registry/GitHub connectivity errors prevent initialization, a trusted same-platform provider package and original dependency lock can be used with a filesystem mirror. Preserve all four unpacked package files under `registry.terraform.io/kreuzwerker/docker/3.6.2/windows_amd64` inside a directory outside the repository. Compare SHA256 hashes against the trusted source, copy the original lock, and use:

```powershell
$Mirror = Read-Host 'Enter absolute path to provider mirror root'
terraform "-chdir=infrastructure/terraform" init "-plugin-dir=$Mirror" -lockfile=readonly
```

This alternative was prepared but not needed for Laxmi, whose online initialization succeeded. The unified script does not pass `-plugin-dir`; if offline operation is required across subsequent init calls, configure a suitable persistent provider installation mirror and verify the full workflow separately. Do not disable TLS or delete the mirror while Terraform may link to it.

## 7. Terraform-to-Ansible data contract

The exporter reads `terraform output -json`, rejects missing, sensitive or empty outputs and validates port/environment/URL consistency. It writes UTF-8 without BOM to `infrastructure/evidence/m4-ansible-vars.json`. The Bash runner validates the exact key set, types, allowed values, IDs, loopback binding and URL consistency before syntax checking and running Ansible with `--extra-vars @file`.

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
| Exporter constant true | platform_verify_terraform_identity |

## 8. Ansible roles and configuration

The local inventory targets localhost with local connection, not SSH. The combined play gathers facts and runs both roles without privilege escalation. `environment_setup` asserts a regular Ubuntu user and valid input values, creates `$HOME/.ai-devops-platform/m4` with mode 0700, renders `platform.json` with mode 0600, validates the template as JSON, then checks ownership, file permissions and selected fields. The JSON records names and operational settings, not ephemeral resource IDs; identical inputs should preserve content and modification timestamp.

`platform_verify` checks Linux Docker connectivity, container running state, labels, environment, restart policy, image ID and revision label, bridge network membership, port binding, Docker health and HTTP home/health responses. Integrated execution additionally verifies actual container/network/image IDs against exported Terraform outputs. The standalone role defaults disable that last identity check unless supplied explicitly. The combined runner requires it to be true. Defaults: HTTP timeout 5 seconds, 10 retries and 3-second delay for health checks. The runner uses `set -euo pipefail` and `tee` to capture the log without hiding a failed playbook status.

To rerun integrated Ansible verification after a successful Terraform deployment (normally use the unified script):

```powershell
.\infrastructure\scripts\export-ansible-vars.ps1
$LinuxRoot = (wsl.exe -d Ubuntu --exec wslpath -a -u (Get-Location).Path | Out-String).Trim()
wsl.exe -d Ubuntu --exec bash "$LinuxRoot/infrastructure/scripts/run-ansible.sh"
```

Use the correct distribution name and do not proceed if export fails. Generated variables must correspond to the current resources, not old deployment evidence.

## 9. Verify the running platform

```powershell
terraform "-chdir=infrastructure/terraform" state list
terraform "-chdir=infrastructure/terraform" plan -input=false -detailed-exitcode
$PlanExit = $LASTEXITCODE
$PlanExit
$Url = terraform "-chdir=infrastructure/terraform" output -raw application_url
$Container = terraform "-chdir=infrastructure/terraform" output -raw container_name
docker inspect $Container --format '{{.State.Health.Status}}'
Invoke-RestMethod "$Url/"
Invoke-RestMethod "$Url/health"
python -m pytest -v
```

Expect three state entries (one data source and two managed resources), plan exit 0, Docker healthy, home text `AI DevOps Platform is running`, health JSON with status healthy and the configured environment, and one passing local test. A repeated unchanged unified deployment should skip apply and Ansible should report no changes. Inspect actual recap rather than assuming a fixed task count for every execution. Check Linux configuration modes with `stat` as the regular Ubuntu user. Verify evidence, state and local tfvars are ignored; the lock file and example must be trackable.

## 10. Controlled experiments and recovery

Perform only in the dedicated local lab and never repeat completed experiments merely to update documentation. Record the baseline, inspect the plan and preserve unrelated resource identities. Each experiment requires separate evidence.

- Invalid inputs: `terraform "-chdir=infrastructure/terraform" plan "-var=host_port=70000"` should fail validation; likewise invalid names or environment. No apply.
- Parameter change: create a saved plan with `-var=app_env=testing` and review expected container replacement. Apply only that reviewed plan, verify testing health, then plan and apply using the original local development inputs. Verify image/network preservation and final convergence.
- Outage/drift: stop only the dedicated M4 container, verify the outage, run integrated verification expecting failure, then review a Terraform recovery plan and use the unified deployment to restore it. Drift recovery actions depend on actual state; never assume the plan is safe without review. Do not alter unrelated containers.
- Full reproducibility: capture actual container/network/image IDs, Jenkins identity, operational configuration hash/time/mode, export hash, lock hash, protected resource inventories and a private state backup. Generate a destroy plan with `terraform "-chdir=infrastructure/terraform" plan -destroy "-out=m4-reproducibility-destroy.tfplan"`; inspect using `terraform "-chdir=infrastructure/terraform" show m4-reproducibility-destroy.tfplan`. Only if the reviewed plan destroys exactly the dedicated M4 container and network, apply the saved plan with `terraform "-chdir=infrastructure/terraform" apply -input=false m4-reproducibility-destroy.tfplan`. Confirm absence, image preservation, empty managed state and expected HTTP outage. Run unified deployment separately, enter `APPLY`, and verify fresh logs and exports. Container/network IDs and export hash should change; image, Jenkins, unchanged operational config hash/time/mode and lock hash should remain stable. Compare protected inventories before, after destruction and after recreation. Require final no-change plan and healthy app. Do not restore old state over new resources.

A cancelled confirmation leaves resources in their prior state; after a destroy experiment they remain absent until successful recreation. Do not use stale Ansible logs as recreation evidence. Verify fresh IDs in the log and export. This demonstrates infrastructure recreation with the retained image, not rebuilding identical image bytes from source.

## 11. Safety, limitations and next milestones

Keep `.terraform/`, state and backups, `.tfvars`, saved plans, local inventory/vars, vault passwords, logs and `infrastructure/evidence/` private. Track the lock and sample inputs. The Docker build context excludes infrastructure. Docker access and Jenkins root/socket access are highly privileged; use trusted users and restrict Jenkins network exposure. No secrets should be put into exported variables or shared examples. Do not prune images or volumes. The deployment is local, stateless, single-container, uses an existing image and fixed container port, and relies on WSL connectivity. No remote state locking, concurrent deployment protection, registry, automatic rollback, production secrets management, Kubernetes, integrated monitoring or AI remediation is implemented. Docker health and HTTP checks are point-in-time observations. The template does not store ephemeral identities; those remain in the exported vars. The provider lock pins provider selection, not all software dependencies.

## 12. Closure checklist

- [ ] Validate source, format, provider lock and local input protections.
- [ ] Review plan and verify unified deployment, health and exact identities.
- [ ] Verify repeat execution, controlled failures and recovery using individual evidence.
- [ ] Verify full recreation and preservation of unrelated resource inventories.
- [ ] Run regression test and final no-change plan.
- [ ] Review common documentation and individual records; compare common files across repositories.
- [ ] Stage only intended tracked source, lock, examples and documentation; inspect staged diff and secrets.
- [ ] Commit and push the M4 feature branch, create PR against main, review and merge independently; verify synchronization and record actual closure evidence.

Related: [README](../README.md), [architecture](architecture.md), [project overview](project-overview.md), [Jenkins guide](jenkins-cicd.md).
