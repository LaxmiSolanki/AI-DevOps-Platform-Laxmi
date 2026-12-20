# M9 | Automated deployment and centralized DevOps dashboard

Common guide for both project members. Individual acceptance and environment details belong in separate records.

## Quick start (Windows PowerShell)

Use existing repository root and activated M8 venv. Start Docker Desktop in Linux mode and Kubernetes. Check `git status`, `python -m pytest -q`, `docker --context desktop-linux info`, `kubectl --context docker-desktop get --raw=/readyz`, and `kubectl --context docker-desktop -n monitoring get deployments`. Require clean main, 47 tests and healthy environment. Do not run simultaneous CLI recovery or deployment operations.

Extract the downloaded ZIP outside your repository. In your repository root:

```powershell
git switch main
git pull --ff-only origin main
git switch -c feature/m9-automated-deployment
$Package = "$env:USERPROFILE\Downloads\M9-Common-Implementation"
python "$Package\install.py"
if ($LASTEXITCODE -ne 0) { throw 'Installation failed' }
python -m pytest -q
if ($LASTEXITCODE -ne 0) { throw 'Tests failed' }
git diff --check
python -m m9_dashboard.server
```

Adjust Package to actual extraction folder. Stop at any Git failure; if branch already exists, review before switching. Expect 59 total tests (47 + 12). Existing requirements are unchanged. Open http://127.0.0.1:8090/ (exact address, not localhost). If port occupied, stop only the known prior dashboard instance; do not terminate unrelated processes. Keep this terminal open. One dashboard process only. Ctrl+C after all jobs finish. No new packages needed beyond M8.

Optional Gemini: before starting server, use secure prompt in the same terminal:

```powershell
$Key = Read-Host 'Gemini API key' -AsSecureString
$env:GEMINI_API_KEY = [System.Net.NetworkCredential]::new('', $Key).Password
Remove-Variable Key
$env:GEMINI_MODEL = 'gemini-3.1-flash-lite'
```

Use your previously verified model; verify quota and availability. No key needed for local fallback. The provider receives only application kind and fixed port for onboarding, not raw source. M7 incident analysis uses its existing sanitizer. Gemini output is advice, never executed. Remove session key after closing dashboard.

For an already installed or merged M9 checkout, do not rerun the installer or create another branch. Activate the existing environment, run the 59-test baseline and start the server directly.

The dashboard preserves expanded evidence and text selection during polling, supports copying logs and evidence, and accepts root URL query parameters. Generated workloads include a startup probe; verify it on a fresh deployment before claiming live acceptance of that improvement.

## Presentation sequence

1. First show the dashboard and click Collect health, metrics & logs (optionally Gemini). Open observability.json; inspect health, reference AI findings, Prometheus metrics and structured Loki logs. Missing metrics or collection errors are not healthy evidence. Generate reference traffic via `kubectl --context docker-desktop get --raw=/api/v1/namespaces/ai-devops/services/http:ai-devops-platform-service:5000/proxy/` and wait a scrape interval if logs empty.
2. Tick trusted source approval and click Built-in static demo. This uses actual Docker/Kubernetes commands, not mock simulation. It requires python:3.13-slim available locally or pull access. Watch live logs and stage messages. Wait for HTTP verification and completed status. Open generated Dockerfile, Jenkinsfile, manifest and analysis JSON. If it fails, inspect real error; no success is fabricated.
3. To demonstrate GitHub onboarding, create a **separate public demo repository** with only `index.html` (or use the sample Flask source in the package). Push files there, then paste its HTTPS GitHub URL and click Deploy repository. Only trusted code: Docker builds and application code can be hostile. The platform does not support arbitrary repositories, private repos, custom Dockerfiles, nested project roots, databases, build systems, secrets or multi-service applications. Static demo does not prove GitHub connectivity; do the GitHub run separately.
4. Select the completed deployment and copy its displayed port-forward command into another PowerShell terminal. Browse http://127.0.0.1:8085/. If occupied choose a free port and adjust URL. Stop the port-forward before using another job. Click Inspect selected deployment to show live deployment status, events, pod logs and HTTP response. This creates a separate inspection history item.
5. For an approved failure demo, first ensure M8 baseline healthy and no active journal. Tick approval and click F02 bad image & recover; confirm. This operates on the **original M8 reference application**, not new onboarded workloads. Observe recovery and open incident.json; require failure_observed and recovery_verified. F01 outage may interrupt the reference application for several minutes. Do not run during a time-constrained presentation unless rehearsed. Existing evidence may be shown as historical evidence instead. Never call it live if it is not.
6. Run Collect health again and confirm original baseline. Show run history and generated artifacts. Screenshot actual outcomes separately for each member.

## Architecture and execution boundaries

Browser (loopback) -> dashboard single worker -> Git clone -> AST/marker analysis -> optional Gemini advisory -> deterministic configuration -> local Docker build -> unique Kubernetes namespace -> server dry-run -> apply -> rollout -> HTTP service proxy check. Jobs write timestamped logs and JSON reports in ignored m9_dashboard/runtime. Browser polls every 2.5 seconds.

M7 collectors and M8 Engine are imported unchanged. M6 metrics and Loki cover reference workload only; new app uses direct Kubernetes logs/events/HTTP. Generated Jenkinsfile is for build review, not executed by M9; existing project Jenkins tests are extended to copy m9_dashboard. Jenkins build/PR remain operator tasks. Static generated server and Flask development server are lab-only.

## Recovery and limitations

No automatic retry or deletion of failed new namespace: inspect logs and events, fix source and deploy again (new namespace). A failed build creates no namespace. A failed apply/rollout may leave scoped resources. To clean up, stop port-forward, select exact job ID from history and inspect `kubectl --context docker-desktop -n <job-id> get all`; only after verifying the namespace is the isolated M9 job and no unrelated resources, run `kubectl --context docker-desktop delete namespace <job-id>` and optionally `docker --context desktop-linux image rm <job-id>:local`. Never delete ai-devops, monitoring or Jenkins resources. No blanket prune. M8 recover button only when previous experiment stopped and journal exists. For emergency use original `python -m recovery_engine.cli recover --approve`; retain journal if recovery fails. Do not start another process while worker runs. Dashboard restart marks unfinished jobs interrupted, not recovered. No cancellation, distributed lock, authentication beyond loopback/CSRF, production isolation, automatic app port inference, webhook, external registry, application test execution, generic AI-driven repair or auto Jenkins trigger. Source filters and container restrictions are not a sandbox; do not run untrusted source. Logs may contain application secrets; keep runtime private. Gemini fallback is explicit. All generated workloads have one replica and root HTTP probe; applications must support that route. Local image visibility requires the working M5 kubeadm/image-store configuration. History survives dashboard restart but is local disk only. Deployments do not auto-clean; limit demo runs for laptop resources.

## Git acceptance

After successful local tests and live demo, review `git status --short`, `git diff --check`, and stage only `m9_dashboard`, `tests/test_m9_dashboard.py`, `docs/m9-dashboard.md`, `Jenkinsfile`, `.gitignore`, `.dockerignore`, `README.md`. Ensure `git check-ignore m9_dashboard/runtime/` succeeds and `git ls-files m9_dashboard/runtime` is empty. Review staged diff; never commit credentials or evidence. Commit `feat(m9): add automated deployment and centralized dashboard`, push `git push -u origin feature/m9-automated-deployment`. In existing Jenkins job set SCM branch to feature, verify checkout and full tests, review PR to main, merge after acceptance, then `git switch main`, `git pull --ff-only origin main`, restore Jenkins branch main and build. Do not declare M9 complete before live checks, feature and main Jenkins success, and verified merge and clean synchronized main. Record separate actual results and PR/build IDs.
