# Individual Verification Results — Laxmi Solanki

**Baseline:** 12 December 2026, M3.9.6. This record covers Laxmi's repository only. See [environment profile](environment-profile.md) for configuration and [Jenkins guide](jenkins-cicd.md) for shared procedures. Observed results, historical reports, inferred classifications and pending checks are distinguished below.

## 1. Evidence scope and status

The final build console, PowerShell collection output, image inspection, build history and documentation verification supplied during M3.9 establish the current technical CI baseline. Earlier milestone results are historical; a successful image build alone is not evidence that its runtime endpoints work. At this historical baseline, final smoke testing and Pull Request were pending. See sections 11–14 for the subsequent verified results and current closure status.

## 2. Historical M0–M2 baseline

M0 repository setup and M1 Flask, virtual environment, environment configuration and health testing were completed according to the original README and Git history. M2 packaged the application and historically verified both endpoints, Docker health, runtime environment overrides and controlled container stop/restart. The original common README records M2 PR #3; the individual PR number is not independently confirmed here.

| Historical artifact | Observed reference |
|---|---|
| M1 foundation | `f0937ce` |
| M1 documentation | `951b7d9` |
| M2 containerization | `1559c55` |
| M2 README update | `b5f153e` (commit subject references #5) |
| M2 image | `ai-devops-platform:m2`, `4f5eba2a8a8d` |
| M2.10 image | `ai-devops-platform:m2.10`, `b88e6ba3308a` |
| M2 container | `ai-devops-platform-m2`, `a0e63d59bdac` |
| M2 container at M3.9.1 | Exited (137), not currently running |

## 3. M3 source-control baseline

- Branch: `feature/m3-jenkins-cicd`.
- Technical HEAD: `2665d1be2fe01f2af3538fe5b459aff7e7750ff9`.
- Commit subject: `fix(m3): initialize Jenkins parameter environment variables with defaults after error`.
- At M3.9.1 the working tree was clean and the branch reported up to date with origin. `git ls-files -- Jenkinsfile` confirmed that the pipeline was tracked.

| Commit (short) | Recorded subject |
|---|---|
| `e505ddb` | chore(m3): add Jenkins Docker setup and deployment strategy |
| `c51a6b2` | feat(m3): automate dependency installation and pytest in Docker |
| `61af9a0` | test(m3): restore passing health test after CI failure verification |
| `dec7eb8` | feat(m3): parameterize Jenkins pipeline for reusable CI builds |
| `9a83f62` | fix(m3): initialize Jenkins parameter environment variables with defaults |
| `2665d1b` | fix(m3): initialize Jenkins parameter environment variables with defaults after error |

This is the history reported by the supplied `git log -15 --oneline`, not a reconstructed full history. The exact earlier failure commit is not independently identified in that output.

## 4. M3 CI experiments and build history

| Build | Reported status | Experiment / evidence qualification |
|---|---|---|
| #6 | SUCCESS | Earlier baseline; image present; previous runtime verification reported |
| #7 | FAILURE | Intentional test failure classification inferred; inspect console to confirm |
| #8 | SUCCESS | Recovery classification inferred from history and restored-test commit; image present |
| #9, #10, #12, #13 | FAILURE | Intermediate builds; exact causes not established here |
| #14 | SUCCESS | Default-parameter classification inferred; image present |
| #15 | SUCCESS | Alternative image name confirmed by demo tag; exact test parameters not independently inspected |
| #16 | FAILURE | Invalid configuration rejection classification inferred; inspect console to confirm |
| #17 | SUCCESS | Default parameters confirmed by full console and local image inspection |
| #18 | SUCCESS | Final CI on documentation revision; independent runtime and shutdown verified in sections 12–14 |

Build #11 is not established by the supplied visible history. Build numbers are local to this Jenkins job. Do not substitute another member's numbers. Failure experiments are part of the quality-gate validation, not a claim of automated remediation. The expected result of an intentional failed test or invalid input is that subsequent packaging is skipped; the specific failed-run console evidence remains to be checked where noted.

## 5. Successful technical baseline build #17 — verified

| Item | Observed value |
|---|---|
| Job | `ai-devops-platform-ci` |
| Trigger | Started by user Laxmi |
| Checked-out revision | `2665d1be2fe01f2af3538fe5b459aff7e7750ff9` |
| TEST_IMAGE | `python:3.13-slim` |
| IMAGE_NAME | `ai-devops-platform` |
| DOCKERFILE_PATH | `Dockerfile` |
| APP_ENV (test) | `development` |
| Checkout | Passed |
| Validate Configuration | Passed |
| Verify Environment | Passed |
| Automated Tests | 1 passed in 0.23s |
| Test exit code | 0 |
| Build Docker Image | Passed (`docker buildx build --load`) |
| Overall result | `Finished: SUCCESS` |
| Artifact | `ai-devops-platform:ci-17` |
| Full image ID | `sha256:9d1d51a50f3dfb822c89cf708f1118681c58b5591ec10dc1487701949881903f` |

The console shows creation of a temporary test container, copying all four required inputs, installation of dependencies, pytest execution and `docker rm -f` via the shell EXIT trap. The later container inventory reports no containers matching the Python 3.13 slim ancestor filter. Cleanup is best effort, and that inventory does not establish cleanup for every possible test image or interruption.

## 6. Local regression and image metadata

| Check | Observed result |
|---|---|
| Local Python | 3.13.13 |
| Local pytest | 9.1.1 |
| Local test | `tests/test_health.py::test_health` PASSED |
| Local result | 1 passed in 0.58s |
| Local exit code | 0 |
| OCI revision label | `2665d1be2fe01f2af3538fe5b459aff7e7750ff9` |
| Local HEAD at image inspection | Same full revision |
| Image runtime Python | 3.13.18 |
| Image runtime APP_ENV | `development` |
| Image runtime APP_PORT | `5000` |

The uploaded final test verifies HTTP 200 and JSON status `healthy`. This is not full test coverage. The matching revision label establishes source traceability, not byte-for-byte reproducibility. After documentation commits, compare this image to the historical checked-out revision rather than requiring a match with newer HEAD.

## 7. Preserved images and runtime state

| Image tag | Short image ID | Reported size |
|---|---|---|
| `ai-devops-platform:ci-6` | `89b1033aa16a` | 217 MB |
| `ai-devops-platform:ci-8` | `3e5fffee93fe` | 217 MB |
| `ai-devops-platform:ci-14` | `965bd9ef30d5` | 217 MB |
| `ai-devops-platform-demo:ci-15` | `658a19f82412` | 217 MB |
| `ai-devops-platform:ci-17` | `9d1d51a50f3d` | 217 MB |
| `ai-devops-platform:m2.10` | `b88e6ba3308a` | 216 MB |
| `ai-devops-platform:m2` | `4f5eba2a8a8d` | 227 MB |

All seven tags were observed in the follow-up inventory. Sizes can include shared layers and should not be summed as physical storage use. Jenkins was running; the earlier CI-6 container `626df6003408` was stopped with exit 137. Earlier CI-6 runtime checks were reported as successful; an independent CI-17 runtime smoke test was not established; the later CI-18 runtime test is recorded in section 13. Other existing containers are outside this documentation task and must be preserved.

## 8. Common documentation integrity (M3.9.2–M3.9.5)

The downloaded and local copies were reported to have matching SHA256 hashes for each common file. The original common artifacts were rechecked during preparation of this record. Their full architecture and project overview roadmap rows and collaboration text are present; apparent truncation in earlier pasted diffs does not require an individual edit.

| Repository path | Bytes | Lines | SHA256 (download bytes) |
|---|---:|---:|---|
| `README.md` | 49975 | 1847 | `9F03938CD93ADA641BFD62CAEB3EBA18E4B72329D0CFB87ED183BBA0803577D0` |
| `docs/jenkins-cicd.md` | 23659 | 452 | `6ED5C451F0B1AB4CC76070081C1EC21834FB28B70F3CB6CDE66344CB7BB5C275` |
| `docs/architecture.md` | 14212 | 194 | `2AF0C2B6B20D74D31AE8B9E5054AE783673F416A317F403EFAF2AA1C9B6B3526` |
| `docs/project-overview.md` | 15433 | 198 | `B2214A0129B8CAA21DC6203857256F5B4998963746C7B4F4F28D1ED3B346DE26` |

The four files total 103,279 bytes and 2,691 lines. Reported tracked `git diff --check` exit code was 0. The Jenkins guide was untracked and separately checked for trailing whitespace. At this historical baseline, full staged checks, link resolution, visual rendering and adoption by the other repository were not yet established. See section 11 for subsequent checks. LF/CRLF conversion may change raw file hashes after Git checkout without changing logical Markdown content.

## 9. Verification checklist (updated through M3.10.7 preparation)

- [x] Final default CI build and local regression passed.
- [x] Final image ID, revision label and runtime defaults inspected.
- [x] Seven application image tags preserved in observed inventory.
- [x] Four common documents copied and their reported hashes matched.
- [x] Individual documents copied and verified locally (M3.9.6).
- [x] Local automated documentation structure and relative file link checks passed (M3.9.7).
- [ ] Resolve or explicitly document GitHub Mermaid rendering failure and confirm remaining visual/anchor checks.
- [x] Verify implementation files unchanged; run regression and inspect resources again (M3.9.7).
- [x] Six documentation files committed and pushed (M3.9.8); committed whitespace check subsequently passed.
- [x] Final CI on documentation revision and independent runtime smoke test and shutdown verified (M3.10.2–M3.10.6).
- [ ] Complete Pull Request, merge and final synchronization checks (M3.10).
- [ ] Confirm exact earlier experiment classifications from their consoles if available.

Additional limitations: no independent fresh-job initialization test, Python 3.12 test, alternate Dockerfile selection, second application, automatic webhook, registry publication or automated deployment demonstrated. Integrated monitoring and AI analysis remain future milestones. Backup restore validation is not established in this record.

## 10. Evidence references and update policy

Evidence used: Laxmi's M3.9.1 PowerShell collection, full build #17 console, uploaded implementation files, follow-up image inspection and build-history screenshot, and M3.9.2–M3.9.5 verification outputs. Keep original console logs and screenshots in a suitable private evidence location; do not publish credentials or private configuration. No external screenshot link is asserted here.

Append milestone-specific results, dates, observed commands and artifact revisions as work progresses. Preserve older records rather than rewriting their state to match current HEAD. Use the same structure in the other repository but never copy these individual results as that member's evidence.

- [Common README](../README.md)
- [Architecture](architecture.md)
- [Project overview](project-overview.md)
- [Jenkins guide](jenkins-cicd.md)
- [Environment profile](environment-profile.md)


## 11. Documentation verification and publication (M3.9.6–M3.10.1)

The six-document inventory was verified before the documentation commit: 120,195 bytes, 2,975 lines, 80 numbered sections, six matching SHA256 fingerprints, 59 relative file link checks with zero broken paths, and zero trailing whitespace occurrences. Three Mermaid definitions were present; balanced fences and file existence checks do not prove diagram rendering or heading-anchor correctness. The local regression run passed one test in 0.31s. Twelve required implementation files were found; the tracked implementation comparison returned 0.

| Item | Observed result |
|---|---|
| Documentation commit | `d6f02a9749d14e66e42595329dd602b42b6814f7` |
| Commit subject | `docs(m3): document Jenkins CI/CD setup, architecture and verification` |
| Parent | `2665d1be2fe01f2af3538fe5b459aff7e7750ff9` |
| Changes | Six documentation files; 1,295 insertions, 62 deletions |
| Implementation comparison | Exit code 0 for specified implementation paths |
| Push and synchronization | Local and remote-tracking revisions matched; 0 ahead / 0 behind |
| Committed whitespace check | Exit code 0, confirmed during M3.10.6 |
| Historical environment-profile SHA256 | `2401C1B64C1FF71A8C5DC00295F0453465578147A225A4E142B0DA48B65A52C7` |
| Historical verification-results SHA256 | `3D8F557196F84AB1BA3475778D85B74D174E5AE02057B7F979E8AB87D19ADF63` |

The last fingerprint describes the original M3.9 record, not this updated file. GitHub displayed “Unable to render rich display” for an architecture Mermaid diagram. The exact cause and successful rendering remain unconfirmed; common-document corrections must be coordinated with the other member. Some pre-build evidence was not supplied in full. Later successful CI, metadata and runtime checks establish the technical results but do not retroactively establish every pre-build or visual check.

## 12. Final Jenkins build #18 (M3.10.2–M3.10.4)

| Item | Verified result |
|---|---|
| Job | `ai-devops-platform-ci` |
| Trigger | Started by user Laxmi |
| Checkout revision | `d6f02a9749d14e66e42595329dd602b42b6814f7` |
| TEST_IMAGE | `python:3.13-slim` |
| IMAGE_NAME | `ai-devops-platform` |
| DOCKERFILE_PATH | `Dockerfile` |
| APP_ENV (test) | `development` |
| Checkout | Passed |
| Validate Configuration | Passed |
| Verify Environment | Passed |
| Automated Tests | 1 passed in 0.17s; exit 0 |
| Build Docker Image | Passed; Buildx `--load` |
| Overall result | `Finished: SUCCESS` |
| Image tag | `ai-devops-platform:ci-18` |
| Full image ID | `sha256:c8fb6612792ca613e98e36a2ab108c7964a0289a83f26419615022892ddd5d51` |
| Image size | 217 MB reported |
| OCI revision label | Matches checkout, local HEAD and remote-tracking revision at inspection |
| Temporary test container ID | `2835c4b17c9436890053ef307a532ead045448ff42743ea9cf7dbbc40cd36302` |
| Cleanup | EXIT trap removal command logged; exact-ID search empty; both Python ancestor filters returned zero |

The image ID independently matched the Jenkins console. The stored image configuration is Linux/amd64, working directory `/app`, CMD `python -m app.main`, exposed `5000/tcp`, Python metadata 3.13.18, APP_ENV development and APP_PORT 5000. The health check uses Python urllib to request `http://localhost:5000/health` with a 3s request timeout; interval 30s, Docker timeout 5s, start period 5s, retries 3. The earlier CI-17 image and its original label remain unchanged. Cached image layers were reused; the tests ran afresh. Revision labels are traceability metadata, not signed provenance.

## 13. Final application runtime verification (M3.10.5)

The Jenkins-generated image was run without rebuilding or overriding its runtime defaults:

```powershell
docker run -d --name ai-devops-platform-ci-18 -p 127.0.0.1:5000:5000 ai-devops-platform:ci-18
```

| Item | Observed result |
|---|---|
| Container ID | `d94629ce8b907375d748b179d0e6c37ebf8da27e7e5064fa29c7140e4e83c13c` |
| Container name | `ai-devops-platform-ci-18` |
| Image ID and revision comparisons | Both true |
| Host binding | `127.0.0.1:5000` to `5000/tcp` |
| Root endpoint | HTTP 200; `AI DevOps Platform is running` |
| Health endpoint | HTTP 200; JSON status `healthy`, environment `development` |
| Docker health | healthy |
| Failing streak | 0 |
| Latest health-check exit code | 0 |
| Repeated smoke tests | 5/5 rounds; both endpoints successful in each round |
| Python | 3.13.18 |
| Flask | 3.1.3 |
| pytest | 9.2.0 |
| python-dotenv | 1.2.4 |
| APP_ENV / APP_PORT | development / 5000 |

Both browser screenshots corroborate the endpoint bodies. The uploaded runtime JSON confirms HTTP status codes, image and revision identity, health and repeated checks. Multiple Docker health checks returned exit 0. The Flask development-server warning is expected for this lab; production WSGI deployment is not demonstrated. This is a short functional smoke test, not a load or long-term reliability test. Matching dependency versions in this run do not guarantee future reproducibility.

## 14. Controlled shutdown, preserved resources and closure status (M3.10.6–M3.10.7)

| Item | Observed result |
|---|---|
| Before stop | Running, healthy, failing streak 0, restart count 0 |
| Command | `docker stop ai-devops-platform-ci-18` |
| Stop command exit code | 0 |
| After stop | Running false; status exited; same container and image IDs |
| Process exit code | 137 |
| OOMKilled / Error | false / empty |
| Started (UTC) | `2026-12-12T19:05:39.80291079Z` |
| Finished (UTC) | `2026-12-12T19:14:51.446063387Z` |
| Observed runtime | Approximately 9 minutes 11.64 seconds |
| Port 5000 listeners | 0 |
| Preserved image tags | 8/8, including `ci-18` (`c8fb6612792c`, 217 MB) and all seven tags in section 7 |
| Jenkins | Running; `jenkins_home` and Docker socket mounted read/write |
| Temporary Python containers | 0 for each of the 3.13 and 3.12 ancestor filters |
| Historical logs | Still accessible after stopping |
| Git | Clean; `d6f02a9`; 0 ahead / 0 behind |

The historical CI-6 and M2 containers and prior Jenkins controller were observed stopped; current Jenkins remained running. Exit 137 is consistent with SIGKILL during deliberate shutdown, possibly after the stop timeout; the exact signal path is not independently established. OOMKilled was false. This was a successful stop operation, not proof of graceful application shutdown. The container was retained, not removed.

Evidence files retained outside the repository: `M3.10.5_Runtime_Verification_Laxmi.json`, `M3.10.6_Shutdown_Verification_Laxmi.json`, Build #18 console, PowerShell verification outputs and endpoint screenshots. Both uploaded JSON files parsed successfully and matched on complete container ID, image ID, revision and build number. No repository-relative links to these private evidence files are asserted. The latest shutdown Buildx version line was omitted from the pasted output, but Build #18 demonstrated Buildx functionality.

**Closure status:** CI, artifact traceability, runtime and shutdown verified. This evidence update is prepared for local review and a documentation-only commit; it is not yet committed. Pull Request creation, review, merge and main synchronization remain pending. Build #18 tested `d6f02a9`, not the future evidence commit or merge revision. The Mermaid rendering issue and remaining pre-build evidence are explicitly outstanding. Upasana's adoption and verification remain independent. No automatic deployment, registry publication, integrated monitoring or AI remediation is claimed.
