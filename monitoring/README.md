# M6 Monitoring and observability

Apply from the repository root to the existing Docker Desktop Kubernetes application (M5), using the M6 instrumented application image. Create the monitoring namespace using the Prometheus stack first. Provision the `grafana-admin` Secret in monitoring with key `password` locally before applying Grafana. Never commit credentials.

    kubectl --context docker-desktop apply -f monitoring/prometheus/stack.yaml
    kubectl --context docker-desktop apply -f monitoring/logging/stack.yaml
    kubectl --context docker-desktop apply -f monitoring/grafana/stack.yaml

Prometheus and Grafana use locally available images (Never pull policy). Loki and Alloy use versioned images. Grafana provisions both datasources and the M6 dashboard. The datasource patch JSON is retained as a recovery reference, not required for fresh installation. Existing Grafana pods require replacement to reload subPath provisioning files; this loses ephemeral database state.

    kubectl --context docker-desktop -n monitoring port-forward svc/grafana 3000:3000 --address 127.0.0.1

Login as admin with the locally provisioned password. Keep the Secret synchronized with any UI password change. Explore Loki with `{service="ai-devops-platform"} |= "http_request"` over the last five minutes.

Local demo limitations: ephemeral monitoring data, no Alertmanager notifications, no production HA or authentication for internal Loki, local image dependencies. Alloy uses the verified Laxmi resource profile; slower environments may need a higher CPU allowance and relaxed readiness probe. Upasana's later runtime recovery used 100m CPU request, 1000m limit, readiness initial delay 15s, timeout 5s, period 10s and failure threshold 6; this is not the default manifest. Remaining verification is on Laxmi only.