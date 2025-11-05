# Setup Guide

Complete step-by-step guide to deploy the AKS microservice project.

## Table of Contents

- [Prerequisites](#prerequisites)
- [Initial Setup](#initial-setup)
- [Terraform Deployment](#terraform-deployment)
- [Application Deployment](#application-deployment)
- [Monitoring Setup](#monitoring-setup)
- [Verification](#verification)
- [Troubleshooting](#troubleshooting)

---

## Prerequisites

### Required Tools

1. **Azure CLI** (>= 2.50.0)
   ```bash
   # Install on macOS
   brew install azure-cli

   # Install on Linux
   curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash

   # Verify installation
   az --version
   ```

2. **Terraform** (>= 1.5.0)
   ```bash
   # Install on macOS
   brew tap hashicorp/tap
   brew install hashicorp/tap/terraform

   # Install on Linux
   wget -O- https://apt.releases.hashicorp.com/gpg | sudo gpg --dearmor -o /usr/share/keyrings/hashicorp-archive-keyring.gpg
   echo "deb [signed-by=/usr/share/keyrings/hashicorp-archive-keyring.gpg] https://apt.releases.hashicorp.com $(lsb_release -cs) main" | sudo tee /etc/apt/sources.list.d/hashicorp.list
   sudo apt update && sudo apt install terraform

   # Verify installation
   terraform version
   ```

3. **kubectl** (>= 1.28.0)
   ```bash
   # Install on macOS
   brew install kubectl

   # Install on Linux
   curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
   sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl

   # Verify installation
   kubectl version --client
   ```

4. **Helm** (>= 3.12.0)
   ```bash
   # Install on macOS
   brew install helm

   # Install on Linux
   curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash

   # Verify installation
   helm version
   ```

5. **Docker** (for local testing)
   ```bash
   # Install Docker Desktop from https://www.docker.com/products/docker-desktop

   # Verify installation
   docker --version
   ```

6. **Checkov** (for security scanning)
   ```bash
   pip install checkov

   # Verify installation
   checkov --version
   ```

### Azure Subscription

You need an active Azure subscription with appropriate permissions:
- Contributor or Owner role
- Ability to create Resource Groups
- Ability to create AKS clusters
- Ability to create Azure Container Registry

---

## Initial Setup

### 1. Clone the Repository

```bash
git clone <your-repository-url>
cd aks-microservice-project
```

### 2. Azure Login

```bash
# Login to Azure
az login

# List available subscriptions
az account list --output table

# Set active subscription
az account set --subscription "<subscription-id>"

# Verify current subscription
az account show
```

### 3. Create Service Principal (for GitHub Actions)

```bash
# Create service principal
az ad sp create-for-rbac --name "aks-microservice-sp" \
  --role contributor \
  --scopes /subscriptions/<subscription-id> \
  --sdk-auth

# Save the output JSON - you'll need this for GitHub Secrets
```

---

## Terraform Deployment

### 1. Configure Variables

```bash
cd terraform

# Copy example variables
cp terraform.tfvars.example terraform.tfvars

# Edit with your values
nano terraform.tfvars
```

**Update these values:**
```hcl
project_name        = "aksmicro"
environment         = "dev"
location            = "eastus"
kubernetes_version  = "1.28.3"

tags = {
  Project     = "AKS-Microservice-Assignment"
  Owner       = "YourName"
  Environment = "dev"
}
```

### 2. Run Security Scan

```bash
# Run Checkov to validate security
checkov -d . --output cli

# Save results
checkov -d . --output json > ../scan-results.json

# Review any findings and address critical issues
```

### 3. Initialize Terraform

```bash
# Initialize Terraform
terraform init

# Validate configuration
terraform validate

# Format code
terraform fmt -recursive
```

### 4. Plan Infrastructure

```bash
# Create execution plan
terraform plan -out=tfplan

# Review the plan carefully
```

### 5. Apply Infrastructure

```bash
# Apply the plan
terraform apply tfplan

# This will create:
# - Resource Group
# - Virtual Network and Subnets
# - Network Security Group
# - AKS Cluster
# - Azure Container Registry
# - Key Vault
# - Log Analytics Workspace

# Deployment takes approximately 10-15 minutes
```

### 6. Save Outputs

```bash
# Display outputs
terraform output

# Save important values
terraform output -json > outputs.json

# Get AKS credentials
az aks get-credentials \
  --resource-group $(terraform output -raw resource_group_name) \
  --name $(terraform output -raw aks_cluster_name)

# Verify cluster access
kubectl get nodes
```

---

## Application Deployment

### 1. Configure Docker Build

```bash
cd ../app/backend

# Get ACR name
ACR_NAME=$(cd ../../terraform && terraform output -raw acr_login_server)

# Login to ACR
az acr login --name $(echo $ACR_NAME | cut -d'.' -f1)
```

### 2. Build and Push Docker Image

```bash
# Build the image
docker build -t $ACR_NAME/backend-api:v1.0.0 .

# Push to ACR
docker push $ACR_NAME/backend-api:v1.0.0

# Tag as latest
docker tag $ACR_NAME/backend-api:v1.0.0 $ACR_NAME/backend-api:latest
docker push $ACR_NAME/backend-api:latest
```

### 3. Update Kubernetes Manifests

```bash
cd ../k8s

# Update deployment with actual ACR name
sed -i "s|<ACR_NAME>|$(echo $ACR_NAME | cut -d'.' -f1)|g" deployment.yaml
```

### 4. Deploy to AKS

```bash
# Create namespace
kubectl apply -f namespace.yaml

# Deploy application resources
kubectl apply -f configmap.yaml
kubectl apply -f deployment.yaml
kubectl apply -f service.yaml
kubectl apply -f hpa.yaml
kubectl apply -f servicemonitor.yaml

# Optional: Deploy ingress (requires NGINX Ingress Controller)
# kubectl apply -f ingress.yaml
```

### 5. Verify Deployment

```bash
# Check pods
kubectl get pods -n microservice

# Check services
kubectl get svc -n microservice

# Get external IP (may take a few minutes)
kubectl get svc backend-api -n microservice -w

# Check logs
kubectl logs -n microservice -l app=backend-api --tail=50

# Test health endpoint
EXTERNAL_IP=$(kubectl get svc backend-api -n microservice -o jsonpath='{.status.loadBalancer.ingress[0].ip}')
curl http://$EXTERNAL_IP/health
```

---

## Monitoring Setup

### 1. Install Prometheus Stack

```bash
cd ../../monitoring

# Add Helm repositories
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo add grafana https://grafana.github.io/helm-charts
helm repo update

# Create monitoring namespace
kubectl create namespace monitoring

# Install kube-prometheus-stack (includes Prometheus + Grafana)
helm install prometheus prometheus-community/kube-prometheus-stack \
  -f prometheus-values.yaml \
  -n monitoring

# Wait for pods to be ready
kubectl get pods -n monitoring -w
```

### 2. Access Grafana

```bash
# Get Grafana admin password
kubectl get secret -n monitoring prometheus-grafana \
  -o jsonpath="{.data.admin-password}" | base64 --decode ; echo

# Port forward to access locally
kubectl port-forward -n monitoring svc/prometheus-grafana 3000:80

# Or get LoadBalancer IP
kubectl get svc -n monitoring prometheus-grafana

# Open browser: http://localhost:3000 (or LoadBalancer IP)
# Username: admin
# Password: (from command above)
```

### 3. Import Custom Dashboard

```bash
# The application dashboard is already configured
# Access it in Grafana UI: Dashboards → Backend API Dashboard
```

### 4. Access Prometheus

```bash
# Port forward Prometheus
kubectl port-forward -n monitoring svc/prometheus-kube-prometheus-prometheus 9090:9090

# Open browser: http://localhost:9090
```

### 5. Configure Daily Reports

**Option 1: Grafana Reporting (Manual)**
1. Open Grafana dashboard
2. Click "Share" → "Snapshot"
3. Create snapshot for daily report

**Option 2: Automated Export (requires setup)**
```bash
# Use Grafana API to export dashboard
GRAFANA_IP=$(kubectl get svc -n monitoring prometheus-grafana -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

# Create automated export script (see scripts/export-dashboard.sh)
```

---

## Verification

### 1. Infrastructure Verification

```bash
# Check all AKS nodes
kubectl get nodes

# Check system pods
kubectl get pods -n kube-system

# Check resource quotas
kubectl describe namespace microservice
```

### 2. Application Verification

```bash
# Test all endpoints
EXTERNAL_IP=$(kubectl get svc backend-api -n microservice -o jsonpath='{.status.loadBalancer.ingress[0].ip}')

# Health check
curl http://$EXTERNAL_IP/health

# API endpoints
curl http://$EXTERNAL_IP/api/users

# Metrics endpoint
curl http://$EXTERNAL_IP/metrics
```

### 3. Monitoring Verification

```bash
# Check ServiceMonitor is working
kubectl get servicemonitor -n microservice

# Verify metrics in Prometheus
# Query: http_requests_total{namespace="microservice"}
```

### 4. Security Scan Results

```bash
cd ../terraform

# Generate final security report
checkov -d . --output cli > ../docs/security-scan-report.txt

# Review and document any exceptions
```

---

## Troubleshooting

### Common Issues

**1. Terraform Apply Fails**
```bash
# Check Azure permissions
az role assignment list --assignee <your-service-principal-id>

# Check quota limits
az vm list-usage --location eastus -o table

# Enable detailed logging
export TF_LOG=DEBUG
terraform apply
```

**2. Pods Not Starting**
```bash
# Check pod events
kubectl describe pod <pod-name> -n microservice

# Check logs
kubectl logs <pod-name> -n microservice

# Check image pull status
kubectl get events -n microservice
```

**3. Service External IP Pending**
```bash
# Check service status
kubectl describe svc backend-api -n microservice

# Check load balancer events
kubectl get events -n microservice | grep LoadBalancer

# May need to wait 5-10 minutes for Azure to provision
```

**4. Metrics Not Appearing in Prometheus**
```bash
# Check ServiceMonitor
kubectl get servicemonitor -n microservice -o yaml

# Check Prometheus targets
# Access Prometheus UI → Status → Targets

# Verify pod annotations
kubectl get pod -n microservice -o yaml | grep prometheus
```

**5. ACR Authentication Issues**
```bash
# Re-login to ACR
az acr login --name <acr-name>

# Check AKS has ACR pull permissions
az role assignment list --scope /subscriptions/<sub-id>/resourceGroups/<rg>/providers/Microsoft.ContainerRegistry/registries/<acr-name>
```

### Getting Help

- Check logs: `kubectl logs -n <namespace> <pod-name>`
- Check events: `kubectl get events -n <namespace>`
- Check AKS diagnostics in Azure Portal
- Review Terraform state: `terraform show`

---

## Next Steps

1. ✅ Infrastructure deployed
2. ✅ Application running
3. ✅ Monitoring configured
4. 📚 Review [ARCHITECTURE.md](ARCHITECTURE.md) for system design
5. 🔄 Setup [CI/CD pipelines](CICD.md)
6. 🔒 Review [SECURITY.md](SECURITY.md) for best practices
7. 📊 Configure [daily reporting](MONITORING.md)

---

## Cleanup

When done with the assignment:

```bash
# Delete Kubernetes resources
kubectl delete namespace microservice
kubectl delete namespace monitoring

# Destroy Terraform infrastructure
cd terraform
terraform destroy

# This will remove all Azure resources
```

**Cost Note:** Remember to destroy resources when not in use to avoid charges!
