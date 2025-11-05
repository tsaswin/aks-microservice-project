# Monitoring Documentation

Comprehensive guide to monitoring the AKS microservice application using Prometheus and Grafana.

---

## Overview

The monitoring stack consists of:
- **Prometheus:** Metrics collection and storage
- **Grafana:** Visualization and dashboards
- **Alertmanager:** Alert routing and management
- **Node Exporter:** Node-level metrics
- **Kube State Metrics:** Kubernetes object metrics

---

## Architecture

```
┌──────────────────────────────────────────────────────┐
│              Application Pods                        │
│  ┌────────────┐         ┌────────────┐             │
│  │ Backend API│         │ Backend API│             │
│  │  /metrics  │         │  /metrics  │             │
│  └─────┬──────┘         └─────┬──────┘             │
│        │                      │                     │
└────────┼──────────────────────┼─────────────────────┘
         │                      │
         └──────────┬───────────┘
                    │ Scrape every 30s
                    ▼
         ┌────────────────────┐
         │  ServiceMonitor    │
         │       (CRD)        │
         └──────────┬─────────┘
                    │
                    ▼
         ┌────────────────────┐
         │    Prometheus      │
         │  - Store metrics   │
         │  - Run queries     │
         │  - Evaluate alerts │
         └──────────┬─────────┘
                    │
                    ▼
         ┌────────────────────┐
         │     Grafana        │
         │  - Dashboards      │
         │  - Visualization   │
         │  - Alerts          │
         └────────────────────┘
```

---

## Installation

### Install Prometheus Stack

```bash
# Add Helm repositories
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update

# Create namespace
kubectl create namespace monitoring

# Install kube-prometheus-stack
helm install prometheus prometheus-community/kube-prometheus-stack \
  -f monitoring/prometheus-values.yaml \
  -n monitoring

# Wait for pods to be ready
kubectl get pods -n monitoring -w
```

### Verify Installation

```bash
# Check all resources
kubectl get all -n monitoring

# Check Prometheus
kubectl get prometheus -n monitoring

# Check ServiceMonitors
kubectl get servicemonitor -n monitoring

# Check Alertmanager
kubectl get alertmanager -n monitoring
```

---

## Accessing Monitoring Tools

### Method 1: Port Forwarding (Local Access)

#### Access Grafana
```bash
# Port forward Grafana
kubectl port-forward -n monitoring svc/prometheus-grafana 3000:80

# Open browser
open http://localhost:3000

# Default credentials
# Username: admin
# Password: admin (or get from secret)
```

**Get Grafana Password:**
```bash
kubectl get secret -n monitoring prometheus-grafana \
  -o jsonpath="{.data.admin-password}" | base64 --decode ; echo
```

#### Access Prometheus
```bash
# Port forward Prometheus
kubectl port-forward -n monitoring svc/prometheus-kube-prometheus-prometheus 9090:9090

# Open browser
open http://localhost:9090
```

#### Access Alertmanager
```bash
# Port forward Alertmanager
kubectl port-forward -n monitoring svc/prometheus-kube-prometheus-alertmanager 9093:9093

# Open browser
open http://localhost:9093
```

### Method 2: LoadBalancer (External Access)

**Modify Grafana service:**
```bash
kubectl patch svc prometheus-grafana -n monitoring \
  -p '{"spec": {"type": "LoadBalancer"}}'

# Get external IP
kubectl get svc prometheus-grafana -n monitoring

# Access via external IP
http://<EXTERNAL-IP>
```

**Security Warning:** For production, use Ingress with TLS and authentication!

---

## Dashboards

### Pre-installed Dashboards

The stack comes with several pre-configured dashboards:

1. **Kubernetes / Compute Resources / Cluster**
   - Overall cluster resource usage
   - Node utilization
   - Namespace resource quotas

2. **Kubernetes / Compute Resources / Namespace (Pods)**
   - Per-namespace pod metrics
   - CPU and memory usage
   - Network I/O

3. **Kubernetes / Compute Resources / Pod**
   - Individual pod metrics
   - Container resource usage
   - Restart counts

4. **Node Exporter Full**
   - System-level metrics
   - Disk I/O
   - Network statistics
   - CPU and memory details

### Custom Application Dashboard

**Location:** `monitoring/dashboards/application-dashboard.json`

**Metrics Displayed:**
- HTTP request rate by method and route
- Response time percentiles (P50, P95, P99)
- Error rate (4xx, 5xx)
- CPU usage per pod
- Memory usage per pod
- Active connections
- Pod status and health

**Import Dashboard:**
1. Open Grafana
2. Go to **Dashboards** → **Import**
3. Upload `application-dashboard.json`
4. Select **Prometheus** as data source
5. Click **Import**

### Creating Custom Dashboards

**Example: Add Request Count Panel**

1. Create new dashboard
2. Add panel
3. Configure query:
   ```promql
   sum(rate(http_requests_total{namespace="microservice"}[5m]))
   ```
4. Set visualization type (Graph, Gauge, Stat, etc.)
5. Configure thresholds and alerts
6. Save dashboard

---

## Metrics

### Application Metrics

Our Node.js backend exposes these metrics at `/metrics`:

#### HTTP Metrics
```promql
# Total HTTP requests
http_requests_total{namespace="microservice", method="GET", route="/api/users", status_code="200"}

# HTTP request duration (histogram)
http_request_duration_seconds_bucket{namespace="microservice", method="GET", route="/api/users"}
```

#### Connection Metrics
```promql
# Active connections
active_connections{namespace="microservice"}
```

#### Node.js Metrics (from prom-client)
```promql
# Process CPU usage
process_cpu_seconds_total{namespace="microservice"}

# Process memory
process_resident_memory_bytes{namespace="microservice"}

# Heap usage
nodejs_heap_size_used_bytes{namespace="microservice"}

# Event loop lag
nodejs_eventloop_lag_seconds{namespace="microservice"}
```

### Kubernetes Metrics

#### Pod Metrics
```promql
# Pod CPU usage
container_cpu_usage_seconds_total{namespace="microservice", pod=~"backend-api-.*"}

# Pod memory usage
container_memory_usage_bytes{namespace="microservice", pod=~"backend-api-.*"}

# Pod network receive
container_network_receive_bytes_total{namespace="microservice"}

# Pod restarts
kube_pod_container_status_restarts_total{namespace="microservice"}
```

#### Deployment Metrics
```promql
# Desired replicas
kube_deployment_spec_replicas{namespace="microservice", deployment="backend-api"}

# Available replicas
kube_deployment_status_replicas_available{namespace="microservice", deployment="backend-api"}

# Ready replicas
kube_deployment_status_replicas_ready{namespace="microservice", deployment="backend-api"}
```

---

## Useful Queries

### Application Performance

**Request Rate (QPS)**
```promql
sum(rate(http_requests_total{namespace="microservice"}[5m]))
```

**Error Rate**
```promql
sum(rate(http_requests_total{namespace="microservice", status_code=~"5.."}[5m]))
/ sum(rate(http_requests_total{namespace="microservice"}[5m]))
```

**95th Percentile Latency**
```promql
histogram_quantile(0.95,
  rate(http_request_duration_seconds_bucket{namespace="microservice"}[5m])
)
```

**99th Percentile Latency**
```promql
histogram_quantile(0.99,
  rate(http_request_duration_seconds_bucket{namespace="microservice"}[5m])
)
```

### Resource Usage

**CPU Usage per Pod**
```promql
rate(container_cpu_usage_seconds_total{
  namespace="microservice",
  pod=~"backend-api-.*"
}[5m]) * 100
```

**Memory Usage per Pod**
```promql
container_memory_usage_bytes{
  namespace="microservice",
  pod=~"backend-api-.*"
} / 1024 / 1024
```

**Pod Count**
```promql
count(kube_pod_info{namespace="microservice"})
```

### Availability

**Pod Uptime**
```promql
time() - kube_pod_start_time{namespace="microservice"}
```

**Pod Restart Count**
```promql
sum(kube_pod_container_status_restarts_total{namespace="microservice"})
```

**Pods Not Ready**
```promql
count(kube_pod_status_phase{namespace="microservice", phase!="Running"})
```

---

## Alerting

### Creating Alerts

**Example Alert Rule:**
```yaml
apiVersion: monitoring.coreos.com/v1
kind: PrometheusRule
metadata:
  name: backend-api-alerts
  namespace: microservice
spec:
  groups:
  - name: backend-api
    interval: 30s
    rules:
    - alert: HighErrorRate
      expr: |
        sum(rate(http_requests_total{namespace="microservice", status_code=~"5.."}[5m]))
        / sum(rate(http_requests_total{namespace="microservice"}[5m]))
        > 0.05
      for: 5m
      labels:
        severity: critical
      annotations:
        summary: "High error rate detected"
        description: "Error rate is {{ $value | humanizePercentage }}"

    - alert: HighLatency
      expr: |
        histogram_quantile(0.95,
          rate(http_request_duration_seconds_bucket{namespace="microservice"}[5m])
        ) > 1
      for: 5m
      labels:
        severity: warning
      annotations:
        summary: "High latency detected"
        description: "P95 latency is {{ $value }}s"

    - alert: PodCrashLooping
      expr: |
        rate(kube_pod_container_status_restarts_total{namespace="microservice"}[15m]) > 0
      for: 5m
      labels:
        severity: critical
      annotations:
        summary: "Pod is crash looping"
        description: "Pod {{ $labels.pod }} is restarting"

    - alert: HighMemoryUsage
      expr: |
        container_memory_usage_bytes{namespace="microservice", pod=~"backend-api-.*"}
        / container_spec_memory_limit_bytes{namespace="microservice", pod=~"backend-api-.*"}
        > 0.9
      for: 5m
      labels:
        severity: warning
      annotations:
        summary: "High memory usage"
        description: "Pod {{ $labels.pod }} memory usage is {{ $value | humanizePercentage }}"
```

**Apply Alert Rules:**
```bash
kubectl apply -f alert-rules.yaml
```

### Configuring Alertmanager

**Example Alertmanager configuration:**
```yaml
global:
  resolve_timeout: 5m

route:
  group_by: ['alertname', 'cluster', 'service']
  group_wait: 10s
  group_interval: 10s
  repeat_interval: 12h
  receiver: 'default'
  routes:
  - match:
      severity: critical
    receiver: 'critical'
  - match:
      severity: warning
    receiver: 'warning'

receivers:
- name: 'default'
  email_configs:
  - to: 'team@example.com'
    from: 'alertmanager@example.com'
    smarthost: 'smtp.gmail.com:587'
    auth_username: 'alertmanager@example.com'
    auth_password: 'password'

- name: 'critical'
  email_configs:
  - to: 'oncall@example.com'
  slack_configs:
  - api_url: 'https://hooks.slack.com/services/YOUR/SLACK/WEBHOOK'
    channel: '#alerts'
    text: '{{ range .Alerts }}{{ .Annotations.description }}{{ end }}'

- name: 'warning'
  email_configs:
  - to: 'team@example.com'
```

---

## Daily Reports

### Manual Dashboard Export

**Method 1: Snapshot**
1. Open dashboard in Grafana
2. Click **Share** icon (top-right)
3. Go to **Snapshot** tab
4. Click **Local Snapshot**
5. Copy URL or download

**Method 2: PDF Export** (requires Grafana Enterprise or image renderer plugin)
1. Install grafana-image-renderer plugin
2. Open dashboard
3. Click **Share** → **Export** → **Save as PDF**

### Automated Reports

**Using Grafana Reporter:**

```bash
# Install grafana-reporter
docker run -d -p 8686:8686 \
  -e "GF_SERVER_ROOT_URL=http://grafana:3000" \
  izakmarais/grafana-reporter:latest

# Generate report
curl http://localhost:8686/api/v5/report/dashboard-name?from=now-24h&to=now > report.pdf
```

**Using Custom Script:**

Create `scripts/export-dashboard.sh`:
```bash
#!/bin/bash
GRAFANA_URL="http://prometheus-grafana.monitoring"
API_KEY="your-api-key"
DASHBOARD_UID="backend-api-dashboard"
DATE=$(date +%Y-%m-%d)

# Export dashboard
curl -H "Authorization: Bearer $API_KEY" \
  "$GRAFANA_URL/api/dashboards/uid/$DASHBOARD_UID" > dashboard-$DATE.json

# Send via email or store
mail -s "Daily Dashboard Report" team@example.com < dashboard-$DATE.json
```

**Schedule with CronJob:**
```yaml
apiVersion: batch/v1
kind: CronJob
metadata:
  name: daily-report
  namespace: monitoring
spec:
  schedule: "0 9 * * *"  # Every day at 9 AM
  jobTemplate:
    spec:
      template:
        spec:
          containers:
          - name: reporter
            image: curlimages/curl
            command:
            - /bin/sh
            - -c
            - |
              # Export dashboard logic here
          restartPolicy: OnFailure
```

---

## Performance Monitoring

### Key Performance Indicators (KPIs)

**1. Availability**
```promql
# Uptime percentage
(1 - sum(rate(http_requests_total{status_code=~"5.."}[24h]))
/ sum(rate(http_requests_total[24h]))) * 100
```

**2. Latency**
- P50: 50th percentile
- P95: 95th percentile
- P99: 99th percentile

**3. Throughput**
```promql
sum(rate(http_requests_total[5m]))
```

**4. Error Rate**
```promql
sum(rate(http_requests_total{status_code=~"5.."}[5m]))
/ sum(rate(http_requests_total[5m])) * 100
```

### SLIs (Service Level Indicators)

Define and track:
- **Availability:** 99.9% uptime
- **Latency:** P95 < 500ms
- **Throughput:** 1000 RPS
- **Error Rate:** < 0.1%

---

## Troubleshooting

### Metrics Not Showing

**Check ServiceMonitor:**
```bash
kubectl get servicemonitor -n microservice -o yaml
```

**Check Prometheus Targets:**
1. Access Prometheus UI
2. Go to **Status** → **Targets**
3. Verify targets are **UP**
4. Check for errors

**Check Pod Labels:**
```bash
kubectl get pods -n microservice --show-labels
```

**Verify Metrics Endpoint:**
```bash
kubectl port-forward -n microservice pod/backend-api-xxx 8080:8080
curl http://localhost:8080/metrics
```

### High Resource Usage

**Check Prometheus Storage:**
```bash
kubectl top pod -n monitoring
kubectl describe pvc -n monitoring
```

**Reduce Retention:**
```yaml
# In prometheus-values.yaml
retention: 7d  # Reduce from 15d
retentionSize: "5GB"  # Reduce from 10GB
```

**Optimize Scrape Intervals:**
```yaml
# In servicemonitor
interval: 60s  # Increase from 30s
```

---

## Best Practices

1. **Define SLOs:** Set Service Level Objectives
2. **Monitor Key Metrics:** Focus on RED (Rate, Errors, Duration)
3. **Set Meaningful Alerts:** Avoid alert fatigue
4. **Regular Reviews:** Review dashboards weekly
5. **Document Runbooks:** Link alerts to runbooks
6. **Capacity Planning:** Monitor trends for scaling
7. **Security:** Protect Grafana with authentication
8. **Backup:** Export dashboards regularly

---

## References

- [Prometheus Documentation](https://prometheus.io/docs/)
- [Grafana Documentation](https://grafana.com/docs/grafana/latest/)
- [PromQL Guide](https://prometheus.io/docs/prometheus/latest/querying/basics/)
- [Kube-Prometheus-Stack](https://github.com/prometheus-community/helm-charts/tree/main/charts/kube-prometheus-stack)
