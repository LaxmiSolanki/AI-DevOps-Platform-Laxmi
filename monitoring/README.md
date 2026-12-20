# M6 Monitoring and Observability

## Prerequisites

- Docker Desktop with Kubernetes enabled.
- Existing M5 Kubernetes application deployment.
- M6 instrumented application image deployed.
- Required monitoring container images available locally.
- Kubernetes context: docker-desktop.

## Installation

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

## Environment-specific Alloy configuration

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

## Verification

    kubectl --context docker-desktop -n monitoring get deployments
    kubectl --context docker-desktop -n ai-devops get deployments

Verify that all five monitoring deployments are ready:

- Prometheus
- Grafana
- kube-state-metrics
- Loki
- Alloy

## Grafana access

    kubectl --context docker-desktop -n monitoring port-forward svc/grafana 3000:3000 --address 127.0.0.1

Open http://127.0.0.1:3000 in a browser.

Login as admin using the locally provisioned password.
Keep the Kubernetes Secret synchronized with any UI password change.

In Grafana Explore, select Loki and query:

    {service="ai-devops-platform"} |= "http_request"

Use a recent time range and generate application requests
when verifying fresh logs.

## Verification outcome

Both Laxmi Solanki and Upasana Parmar successfully completed
M6 runtime verification, including application health,
Prometheus targets, alert rules and centralized logging.

## Known limitations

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
