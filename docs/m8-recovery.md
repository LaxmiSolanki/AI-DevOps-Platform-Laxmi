# M8 controlled failure and recovery

Run exclusively on the trusted Docker Desktop academic cluster. Do not run concurrent deployments, autoscaling or other experiments. Use one or two existing healthy replicas. No change to M4, monitoring configuration, Secrets or application image build is required.

From root with existing venv active:

```
python -m pytest -q
python -m recovery_engine.cli baseline
python -m recovery_engine.cli outage --approve --ai
python -m recovery_engine.cli image --approve --ai
```

Omit `--ai` for local analysis. Set GEMINI_API_KEY and GEMINI_MODEL using the M7 secure prompt if needed. Each run saves before/during/after snapshots and result in ignored `recovery_engine/evidence/`. A journal is created before the mutation. Normal failure/exception triggers recovery in finally. If interrupted by termination, reboot or failed rollback, retain active.json and run `python -m recovery_engine.cli recover --approve` after cluster connectivity returns. Never delete the journal to bypass a guard. If UID or expected field differs, stop and review manually. Journal is trusted local state: do not edit or import it. Recovery uses the saved original replica count or image, not rollout history. The image experiment intentionally preserves old ready replicas with maxUnavailable=0; mismatch need not occur. Outage may last several minutes while waiting for Prometheus firing. Run only with consent and no users relying on the service.

Acceptance: baseline healthy; outage service unavailable with zero available replicas and ApplicationUnavailable firing; bad image pending/container failure observed; both restore service, original replicas and relevant alert inactive. Inspect M7 mode and findings, including historical warnings after recovery; Gemini fallback is not cloud success. Check Docker M4 health independently. Tests are cluster-free. Jenkins uses its existing isolated tests; set branch specifier to */feature/m8-failure-recovery, build and confirm exact revision and passing tests. Review changes, commit, push, PR to main, merge, synchronize main, set Jenkins branch back to */main and build again. Keep individual evidence private.

Limitations: live HTTP 5xx and sustained replica-mismatch alert are not automated in this package; M6 guide sections 7.2–7.3 describe previous live procedures. The classifier handles mismatch and M7 handles HTTP 5xx. Do not claim full acceptance until these gaps are independently verified or explicitly deferred. The Kubernetes service proxy is a sampled health check, not continuous availability proof. No autonomous recovery of arbitrary incidents. No live cluster test was possible in the authoring environment. M9 can call Engine.snapshot, Engine.run and Engine.recover and supply an event callback; run operations serially and require explicit authorization.

## Final acceptance scope

- F01: Controlled application outage, Prometheus alert firing,
  Gemini analysis, automatic replica restoration and alert
  clearance were verified in the live Kubernetes environment.
- F02: Invalid container image, deterministic container failure
  detection, Gemini analysis and automatic image restoration
  were verified in the live Kubernetes environment.
- F03: Replica mismatch detection is covered by an automated
  unit test. Live replica metrics and the Prometheus rule
  were verified. Intentional live mismatch injection remains
  a future enhancement.
- F04: The HTTP 5xx Prometheus alert rule was verified as
  loaded and healthy. Live HTTP 5xx injection and automatic
  recovery remain future enhancements.

## Monitoring reliability correction

The Alloy deployment configuration was adjusted to improve
startup and readiness reliability:

- CPU request: 100m
- CPU limit: 500m
- Memory request: 128Mi
- Memory limit: 256Mi
- Readiness initial delay: 15 seconds
- Readiness timeout: 10 seconds
- Readiness period: 10 seconds
- Readiness failure threshold: 6

The corrected configuration passed live rollout verification.
Fresh structured application logs were retrieved from Loki.

## AI analysis limitations

Gemini provides advisory incident analysis and recommendations.
Its interpretations may be incomplete or incorrect.

Application availability does not necessarily indicate that
a deployment rollout is healthy. Kubernetes container waiting
reasons and deterministic findings must take precedence.

Recovery actions are predefined and controlled rather than
generated or executed autonomously by the AI provider.

## M9 integration

The recovery engine, incident evidence, health snapshots and
event reporting provide a foundation for the M9 centralized
dashboard and automated deployment workflow.

The M8 recovery engine currently targets the reference
AI-DevOps Platform workload. Generalized application targeting
requires additional implementation.
