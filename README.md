# AKS Microservice Project

A production-like Azure Kubernetes Service (AKS) environment with microservices, monitoring, security scanning, and automated CI/CD.

## 📋 Overview

This project demonstrates a complete DevOps workflow including:
- Infrastructure provisioning with Terraform
- Security scanning with Checkov
- Microservice deployment on AKS
- CI/CD automation with GitHub Actions
- Monitoring with Prometheus and Grafana
- Daily performance reporting

## 🏗️ Architecture

```
┌─────────────────────────────────────────────────────────┐
│                     Azure Cloud                         │
│  ┌───────────────────────────────────────────────────┐  │
│  │              AKS Cluster                          │  │
│  │  ┌──────────────┐  ┌──────────────┐             │  │
│  │  │  Backend API │  │  Prometheus  │             │  │
│  │  │   (Node.js)  │  │   Grafana    │             │  │
│  │  └──────────────┘  └──────────────┘             │  │
│  └───────────────────────────────────────────────────┘  │
│  ┌──────────────┐  ┌──────────────┐                    │
│  │     ACR      │  │  Key Vault   │                    │
│  └──────────────┘  └──────────────┘                    │
└─────────────────────────────────────────────────────────┘
```

## 🚀 Quick Start

### Prerequisites

- Azure subscription
- Azure CLI (`az`)
- Terraform (>= 1.5.0)
- kubectl
- Helm 3
- Docker
- Git

### Setup Steps

1. **Clone the repository**
   ```bash
   git clone <your-repo-url>
   cd aks-microservice-project
   ```

2. **Configure Azure credentials**
   ```bash
   az login
   az account set --subscription <your-subscription-id>
   ```

3. **Initialize Terraform**
   ```bash
   cd terraform
   cp terraform.tfvars.example terraform.tfvars
   # Edit terraform.tfvars with your values
   terraform init
   ```

4. **Run security scan**
   ```bash
   checkov -d . --output cli
   ```

5. **Deploy infrastructure**
   ```bash
   terraform plan
   terraform apply
   ```

6. **Configure kubectl**
   ```bash
   az aks get-credentials --resource-group <rg-name> --name <aks-name>
   ```

7. **Deploy application**
   ```bash
   kubectl apply -f ../app/k8s/
   ```

8. **Install monitoring**
   ```bash
   cd ../monitoring
   helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
   helm repo add grafana https://grafana.github.io/helm-charts
   helm repo update

   helm install prometheus prometheus-community/kube-prometheus-stack -f prometheus-values.yaml
   helm install grafana grafana/grafana -f grafana-values.yaml
   ```

## 📁 Project Structure

```
aks-microservice-project/
├── terraform/              # Infrastructure as Code
├── app/                    # Application code
│   ├── backend/           # Node.js microservice
│   └── k8s/               # Kubernetes manifests
├── .github/workflows/      # CI/CD pipelines
├── monitoring/             # Prometheus & Grafana configs
├── scripts/                # Automation scripts
└── docs/                   # Documentation
```

## 📊 Monitoring & Dashboards

### Access Grafana
```bash
kubectl port-forward svc/grafana 3000:80 -n monitoring
# Default credentials: admin/admin
```

### View Prometheus
```bash
kubectl port-forward svc/prometheus-kube-prometheus-prometheus 9090:9090 -n monitoring
```

### Daily Reports
- Automated dashboards export CPU, memory, response times
- Snapshots available in Grafana UI
- Metrics retention: 15 days

## 🔒 Security

- **Terraform Scanning**: Checkov validates IaC security
- **Network Policies**: Restricted pod-to-pod communication
- **RBAC**: Azure AD integration enabled
- **Secrets Management**: Azure Key Vault for sensitive data
- **Container Scanning**: Trivy scans Docker images

### Security Scan Results
```bash
cd terraform
checkov -d . --output json > scan-results.json
```

## 🔄 CI/CD Pipeline

### Workflows
1. **terraform-scan.yml**: Validates Terraform on PR
2. **terraform-apply.yml**: Applies infrastructure changes
3. **app-deploy.yml**: Builds and deploys application

### Pipeline Stages
- Build Docker image
- Security scanning
- Push to Azure Container Registry
- Deploy to AKS
- Health check validation

## 📖 Documentation

- [Setup Guide](docs/SETUP.md) - Detailed installation instructions
- [Architecture](docs/ARCHITECTURE.md) - System design and components
- [CI/CD](docs/CICD.md) - Pipeline workflows
- [Monitoring](docs/MONITORING.md) - Observability setup
- [Security](docs/SECURITY.md) - Security best practices

## 💰 Cost Estimation

Approximate monthly costs (pay-as-you-go):
- AKS cluster (2x Standard_B2s): ~$60
- Load Balancer: ~$20
- Storage: ~$10
- Container Registry: ~$5
**Total: ~$95/month**

## 🧹 Cleanup

To destroy all resources:
```bash
cd terraform
terraform destroy
```

## 🤝 Contributing

Feel free to submit issues and enhancement requests!

## 📝 License

MIT License

## 👤 Author

Created for AKS learning assignment

---

**Note**: This is a learning project. Review and adjust configurations for production use.
