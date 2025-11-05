# Architecture Documentation

## Overview

This document describes the architecture of the AKS microservice deployment, including infrastructure components, application design, and monitoring stack.

---

## System Architecture

### High-Level Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                         Azure Cloud                              │
│                                                                   │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │                    Resource Group                           │ │
│  │                                                             │ │
│  │  ┌──────────────────────────────────────────────────────┐  │ │
│  │  │              Virtual Network (10.0.0.0/16)           │  │ │
│  │  │                                                       │  │ │
│  │  │  ┌─────────────────────────────────────────────────┐ │  │ │
│  │  │  │    AKS Subnet (10.0.1.0/24)                     │ │  │ │
│  │  │  │                                                  │ │  │ │
│  │  │  │  ┌──────────────────────────────────────────┐   │ │  │ │
│  │  │  │  │     AKS Cluster (Kubernetes 1.28)        │   │ │  │ │
│  │  │  │  │                                          │   │ │  │ │
│  │  │  │  │  Namespace: microservice                 │   │ │  │ │
│  │  │  │  │  ┌─────────────┐  ┌─────────────┐      │   │ │  │ │
│  │  │  │  │  │ Backend API │  │ Backend API │      │   │ │  │ │
│  │  │  │  │  │   Pod 1     │  │   Pod 2     │      │   │ │  │ │
│  │  │  │  │  └─────────────┘  └─────────────┘      │   │ │  │ │
│  │  │  │  │           │               │             │   │ │  │ │
│  │  │  │  │           └───────┬───────┘             │   │ │  │ │
│  │  │  │  │                   │                     │   │ │  │ │
│  │  │  │  │           Service (LoadBalancer)        │   │ │  │ │
│  │  │  │  │                   │                     │   │ │  │ │
│  │  │  │  └───────────────────┼─────────────────────┘   │ │  │ │
│  │  │  │                      │                         │ │  │ │
│  │  │  │  Namespace: monitoring                        │ │  │ │
│  │  │  │  ┌──────────┐  ┌──────────┐                  │ │  │ │
│  │  │  │  │Prometheus│  │ Grafana  │                  │ │  │ │
│  │  │  │  └──────────┘  └──────────┘                  │ │  │ │
│  │  │  └─────────────────────────────────────────────┘ │  │ │
│  │  └──────────────────────────────────────────────────┘  │ │
│  │                                                          │ │
│  │  ┌──────────────────┐  ┌──────────────┐               │ │
│  │  │ Container        │  │  Key Vault   │               │ │
│  │  │ Registry (ACR)   │  │              │               │ │
│  │  └──────────────────┘  └──────────────┘               │ │
│  │                                                          │ │
│  │  ┌──────────────────┐  ┌──────────────┐               │ │
│  │  │ Log Analytics    │  │     NSG      │               │ │
│  │  │  Workspace       │  │              │               │ │
│  │  └──────────────────┘  └──────────────┘               │ │
│  └─────────────────────────────────────────────────────────┘ │
└────────────────────────────────────────────────────────────────┘
                              │
                              │ Internet
                              │
                    ┌─────────▼─────────┐
                    │   End Users       │
                    │   CI/CD Pipelines │
                    └───────────────────┘
```

---

## Infrastructure Components

### 1. Azure Kubernetes Service (AKS)

**Configuration:**
- **Version:** Kubernetes 1.28.3
- **Node Pool:** 2 nodes (auto-scaling 1-3)
- **VM Size:** Standard_B2s (2 vCPU, 4 GB RAM)
- **Network Plugin:** Azure CNI
- **Network Policy:** Azure Network Policy
- **Identity:** System-assigned managed identity

**Features:**
- Auto-scaling enabled
- Azure AD RBAC integration
- Log Analytics integration
- Azure Policy enforcement
- Maintenance window configured

**Security:**
- RBAC enabled
- Network policies enforced
- Pod security standards
- Private endpoint (optional)

### 2. Virtual Network

**Address Space:** 10.0.0.0/16

**Subnets:**
- AKS Subnet: 10.0.1.0/24
  - Service endpoints for ACR, Key Vault, Storage

**Network Security:**
- Network Security Group with restrictive rules
- Allow HTTP/HTTPS inbound
- Default deny for other traffic

### 3. Azure Container Registry (ACR)

**Configuration:**
- SKU: Basic
- Admin access: Enabled (for CI/CD)
- Public access: Enabled
- Geo-replication: Disabled (can be enabled for Premium SKU)

**Integration:**
- AKS has AcrPull role assignment
- Managed identity authentication

### 4. Azure Key Vault

**Purpose:** Secrets management

**Configuration:**
- SKU: Standard
- Soft delete: 7 days
- RBAC authorization enabled
- Network ACLs: Allow Azure services

**Usage:**
- Store database credentials
- Store API keys
- Store certificates
- AKS CSI driver integration (optional)

### 5. Log Analytics Workspace

**Purpose:** Centralized logging and monitoring

**Configuration:**
- Retention: 30 days
- Pricing tier: PerGB2018

**Features:**
- Container Insights
- Azure Monitor integration
- Custom queries and alerts
- Workbooks for visualization

---

## Application Architecture

### Backend API (Node.js)

**Technology Stack:**
- Runtime: Node.js 18
- Framework: Express.js
- Metrics: prom-client (Prometheus)
- Logging: Winston

**Features:**
- RESTful API endpoints
- Health check endpoints
- Prometheus metrics exposure
- Structured JSON logging
- Graceful shutdown handling

**Endpoints:**
```
GET  /                  - API information
GET  /health            - Health check
GET  /ready             - Readiness probe
GET  /live              - Liveness probe
GET  /metrics           - Prometheus metrics
GET  /api/users         - Sample API endpoint
POST /api/users         - Sample POST endpoint
```

**Metrics Exposed:**
- `http_request_duration_seconds` - Request latency histogram
- `http_requests_total` - Total HTTP requests counter
- `active_connections` - Active connections gauge
- Default Node.js metrics (memory, CPU, GC, etc.)

### Container Design

**Multi-stage Build:**
1. Builder stage: Install dependencies
2. Production stage: Copy only necessary files

**Security:**
- Non-root user (nodejs:1001)
- Read-only root filesystem
- Drop all capabilities
- No privilege escalation
- Minimal Alpine base image

**Health Checks:**
- Docker HEALTHCHECK directive
- HTTP GET to /health endpoint
- 30-second interval

---

## Kubernetes Architecture

### Namespaces

1. **microservice** - Application workloads
2. **monitoring** - Prometheus and Grafana
3. **kube-system** - System components

### Application Resources

#### Deployment
```yaml
Replicas: 2 (managed by HPA)
Strategy: RollingUpdate
Max Surge: 1
Max Unavailable: 0
```

**Pod Specifications:**
- Resources:
  - Requests: 100m CPU, 128Mi memory
  - Limits: 200m CPU, 256Mi memory
- Probes:
  - Liveness: /live endpoint
  - Readiness: /ready endpoint
  - Startup: /health endpoint
- Security Context:
  - Run as non-root (UID 1001)
  - Read-only root filesystem
  - Drop all capabilities

#### Service
```yaml
Type: LoadBalancer
Port: 80 → 8080
Protocol: TCP
Session Affinity: None
```

#### HorizontalPodAutoscaler (HPA)
```yaml
Min Replicas: 2
Max Replicas: 10
Metrics:
  - CPU: 70% threshold
  - Memory: 80% threshold
Scale Down: Stabilization 5 minutes
Scale Up: Immediate
```

#### ConfigMap
- Environment variables
- Application configuration
- Non-sensitive settings

#### ServiceMonitor
- Prometheus scrape configuration
- Metrics endpoint: /metrics
- Scrape interval: 30s

---

## Monitoring Architecture

### Prometheus Stack

**Components:**
1. **Prometheus Server**
   - Metrics collection and storage
   - PromQL query engine
   - Alerting rules evaluation
   - 15-day retention

2. **Prometheus Operator**
   - Manages Prometheus instances
   - ServiceMonitor CRDs
   - Alert management

3. **Alertmanager**
   - Alert routing
   - Notification management
   - Silence management

4. **Node Exporter**
   - Node-level metrics
   - Hardware and OS metrics

5. **Kube State Metrics**
   - Kubernetes object metrics
   - Deployment, pod, service states

### Grafana

**Features:**
- Pre-configured dashboards
- Prometheus data source
- Custom application dashboard
- Alert visualization
- Persistent storage

**Dashboards:**
1. **Backend API Dashboard** (Custom)
   - Request rate
   - Response time (P95)
   - Error rate
   - CPU/Memory usage
   - Active connections
   - Pod status

2. **Kubernetes Cluster** (Imported: 7249)
   - Cluster resource usage
   - Node metrics
   - Namespace resource quotas

3. **Kubernetes Pods** (Imported: 6417)
   - Pod CPU/memory
   - Network I/O
   - Container metrics

4. **Node Exporter** (Imported: 1860)
   - System metrics
   - Disk I/O
   - Network statistics

### Metrics Collection Flow

```
┌──────────────┐       ┌──────────────┐       ┌──────────────┐
│ Backend API  │──────▶│ServiceMonitor│──────▶│  Prometheus  │
│   /metrics   │       │    (CRD)     │       │    Server    │
└──────────────┘       └──────────────┘       └──────────────┘
                                                      │
                                                      │
                                                      ▼
                                              ┌──────────────┐
                                              │   Grafana    │
                                              │  Dashboards  │
                                              └──────────────┘
```

---

## CI/CD Architecture

### GitHub Actions Workflows

#### 1. Terraform Security Scan
**Trigger:** PR or push to terraform/
**Steps:**
1. Checkout code
2. Install Checkov
3. Run security scan
4. Upload results
5. Comment on PR
6. Fail on critical issues

#### 2. Terraform Apply
**Trigger:** Push to main branch
**Steps:**
1. Checkout code
2. Setup Terraform
3. Format check
4. Initialize
5. Validate
6. Plan
7. Apply (on main only)
8. Save outputs

#### 3. Build and Deploy Application
**Trigger:** Push to app/ directory
**Steps:**
1. **Build Phase:**
   - Checkout code
   - Login to Azure & ACR
   - Build Docker image
   - Run Trivy security scan
   - Push to ACR

2. **Deploy Phase:**
   - Get AKS credentials
   - Update manifests
   - Apply Kubernetes resources
   - Wait for rollout
   - Health check verification

### Deployment Flow

```
┌─────────────┐       ┌─────────────┐       ┌─────────────┐
│   Commit    │──────▶│GitHub Actions│──────▶│  Build &    │
│  to main    │       │  Workflow   │       │  Push Image │
└─────────────┘       └─────────────┘       └─────────────┘
                                                    │
                                                    ▼
                                            ┌─────────────┐
                                            │   Deploy    │
                                            │   to AKS    │
                                            └─────────────┘
```

---

## Security Architecture

### Defense in Depth

**Layer 1: Network Security**
- NSG rules
- Network policies
- Service endpoints
- Private endpoints (optional)

**Layer 2: Identity & Access**
- Azure AD integration
- RBAC for AKS
- Managed identities
- Service principal for CI/CD

**Layer 3: Container Security**
- Non-root containers
- Read-only filesystems
- Capability dropping
- Security contexts
- Image scanning (Trivy)

**Layer 4: Secrets Management**
- Azure Key Vault
- Kubernetes secrets
- Never hardcode credentials
- Rotate regularly

**Layer 5: Infrastructure Security**
- Terraform security scanning (Checkov)
- Infrastructure as Code validation
- Automated security checks in CI/CD
- Regular updates and patching

---

## Scalability

### Horizontal Pod Autoscaling
- Scales based on CPU/memory
- Min: 2 pods, Max: 10 pods
- Handles traffic spikes automatically

### Cluster Autoscaling
- Node auto-scaling (1-3 nodes)
- Adds nodes when pod scheduling fails
- Removes nodes when underutilized

### Future Enhancements
- Multi-region deployment
- Azure Front Door for global load balancing
- Redis cache for session management
- Database read replicas

---

## High Availability

### Application Level
- Multiple pod replicas (2+)
- Anti-affinity rules (optional)
- PodDisruptionBudget (optional)
- Rolling update strategy

### Cluster Level
- Multiple nodes across availability zones
- SLA-backed AKS (99.95% uptime)
- Automated health monitoring
- Self-healing pods

### Data Persistence
- Persistent volumes for stateful data
- Azure Disk or Azure Files
- Backup and disaster recovery

---

## Cost Optimization

### Current Configuration
- **AKS Nodes:** 2x Standard_B2s (~$60/month)
- **Load Balancer:** Standard SKU (~$20/month)
- **ACR:** Basic SKU (~$5/month)
- **Storage:** Minimal (~$10/month)
- **Total:** ~$95/month

### Cost Reduction Strategies
1. Use Azure Reserved Instances (save up to 72%)
2. Stop/start dev environments when not in use
3. Right-size VM SKUs based on usage
4. Use spot instances for non-critical workloads
5. Implement auto-scaling to optimize resource usage

---

## Design Decisions

### Why Azure CNI over Kubenet?
- Better network performance
- Direct pod-to-pod communication
- Integration with Azure VNet features
- Easier troubleshooting

### Why LoadBalancer Service over Ingress?
- Simpler for learning purposes
- No need to manage Ingress Controller
- Direct external IP assignment
- Can upgrade to Ingress later

### Why Node.js for Backend?
- Quick to develop
- Easy metrics integration
- Good documentation
- Wide community support

### Why Prometheus over Azure Monitor?
- Standard Kubernetes monitoring
- Flexible query language (PromQL)
- Rich ecosystem of exporters
- Grafana integration

---

## Future Improvements

1. **Ingress Controller:** NGINX or Application Gateway
2. **Certificate Management:** cert-manager with Let's Encrypt
3. **Service Mesh:** Istio or Linkerd
4. **GitOps:** Argo CD or Flux
5. **Database:** Azure Database for PostgreSQL
6. **Caching:** Azure Cache for Redis
7. **CDN:** Azure CDN for static assets
8. **WAF:** Web Application Firewall
9. **Multi-region:** Active-active deployment
10. **Backup:** Velero for cluster backups

---

## References

- [Azure AKS Documentation](https://docs.microsoft.com/azure/aks/)
- [Kubernetes Documentation](https://kubernetes.io/docs/)
- [Prometheus Documentation](https://prometheus.io/docs/)
- [Grafana Documentation](https://grafana.com/docs/)
- [Terraform Azure Provider](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs)
