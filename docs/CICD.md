# CI/CD Documentation

This document explains the Continuous Integration and Continuous Deployment pipeline setup for the AKS microservice project.

---

## Overview

The project uses **GitHub Actions** for CI/CD automation with three main workflows:

1. **Terraform Security Scan** - Validates infrastructure code security
2. **Terraform Apply** - Deploys Azure infrastructure
3. **Application Build & Deploy** - Builds Docker images and deploys to AKS

---

## GitHub Actions Workflows

### 1. Terraform Security Scan

**File:** `.github/workflows/terraform-scan.yml`

**Triggers:**
- Pull requests modifying `terraform/**`
- Pushes to main branch with `terraform/**` changes

**Purpose:**
- Validate Terraform code security with Checkov
- Catch security misconfigurations early
- Provide feedback on pull requests

**Steps:**

```yaml
1. Checkout code
2. Setup Python
3. Install Checkov
4. Run security scan
5. Upload scan results as artifacts
6. Comment results on PR
7. Fail pipeline if critical issues found
```

**Output:**
- Checkov CLI report
- JSON results file
- GitHub PR comment with findings
- Security scan summary

**Example Usage:**
```bash
# Locally test the scan
cd terraform
checkov -d . --output cli
```

---

### 2. Terraform Apply

**File:** `.github/workflows/terraform-apply.yml`

**Triggers:**
- Push to main branch with `terraform/**` changes
- Manual workflow dispatch

**Purpose:**
- Automate infrastructure provisioning
- Ensure consistent deployments
- Track infrastructure changes

**Steps:**

```yaml
1. Checkout code
2. Setup Terraform CLI
3. Format validation (terraform fmt)
4. Initialize Terraform
5. Validate configuration
6. Generate execution plan
7. Apply changes (main branch only)
8. Output resource details
```

**Environment Variables Required:**
```yaml
ARM_CLIENT_ID: ${{ secrets.AZURE_CLIENT_ID }}
ARM_CLIENT_SECRET: ${{ secrets.AZURE_CLIENT_SECRET }}
ARM_SUBSCRIPTION_ID: ${{ secrets.AZURE_SUBSCRIPTION_ID }}
ARM_TENANT_ID: ${{ secrets.AZURE_TENANT_ID }}
```

**Artifacts:**
- Terraform plan file
- Terraform outputs

---

### 3. Application Build & Deploy

**File:** `.github/workflows/app-deploy.yml`

**Triggers:**
- Push to main branch with `app/**` changes
- Pull requests modifying `app/**`
- Manual workflow dispatch

**Purpose:**
- Build Docker images
- Security scan containers
- Deploy to AKS cluster
- Verify deployment health

**Jobs:**

#### Job 1: Build
```yaml
Steps:
1. Checkout code
2. Setup Docker Buildx
3. Login to Azure
4. Login to Azure Container Registry
5. Extract image metadata (tags)
6. Build and push Docker image with caching
7. Run Trivy vulnerability scanner
8. Upload security results to GitHub Security
```

**Docker Tags Generated:**
- `latest` (main branch only)
- `<branch-name>` (feature branches)
- `<sha>` (commit SHA)
- `v1.0.0` (semantic version tags)

#### Job 2: Deploy
```yaml
Steps:
1. Checkout code
2. Login to Azure
3. Get AKS credentials
4. Update deployment manifests with ACR name
5. Apply Kubernetes resources
6. Wait for rollout completion
7. Display deployment status
8. Perform health check
```

**Deployed Resources:**
- Namespace
- ConfigMap
- Deployment
- Service
- HPA
- ServiceMonitor

---

## Setup Instructions

### Prerequisites

1. GitHub repository
2. Azure subscription
3. Service Principal with Contributor access

### Step 1: Create Azure Service Principal

```bash
# Create service principal
az ad sp create-for-rbac --name "github-actions-sp" \
  --role contributor \
  --scopes /subscriptions/<subscription-id> \
  --sdk-auth

# Output will be JSON - save this for GitHub secrets
```

**Output Format:**
```json
{
  "clientId": "xxx",
  "clientSecret": "xxx",
  "subscriptionId": "xxx",
  "tenantId": "xxx",
  "activeDirectoryEndpointUrl": "https://login.microsoftonline.com",
  "resourceManagerEndpointUrl": "https://management.azure.com/",
  "activeDirectoryGraphResourceId": "https://graph.windows.net/",
  "sqlManagementEndpointUrl": "https://management.core.windows.net:8443/",
  "galleryEndpointUrl": "https://gallery.azure.com/",
  "managementEndpointUrl": "https://management.core.windows.net/"
}
```

### Step 2: Configure GitHub Secrets

Navigate to: **Repository → Settings → Secrets and variables → Actions**

**Add these secrets:**

| Secret Name | Value | Purpose |
|------------|-------|---------|
| `AZURE_CREDENTIALS` | Full JSON output from service principal | Azure authentication |
| `AZURE_CLIENT_ID` | clientId from JSON | Terraform authentication |
| `AZURE_CLIENT_SECRET` | clientSecret from JSON | Terraform authentication |
| `AZURE_SUBSCRIPTION_ID` | subscriptionId from JSON | Azure subscription |
| `AZURE_TENANT_ID` | tenantId from JSON | Azure AD tenant |
| `ACR_NAME` | Name of Azure Container Registry | Docker image registry |
| `AKS_CLUSTER_NAME` | Name of AKS cluster | Kubernetes cluster |
| `AKS_RESOURCE_GROUP` | Resource group name | Azure resource group |

**How to Add Secrets:**
1. Click "New repository secret"
2. Enter name and value
3. Click "Add secret"

### Step 3: Deploy Infrastructure First

```bash
# Deploy infrastructure manually first time
cd terraform
terraform init
terraform apply

# Note the outputs - you'll need these for GitHub secrets
terraform output
```

**Update GitHub Secrets with Terraform Outputs:**
```bash
# Get values from Terraform
ACR_NAME=$(terraform output -raw acr_login_server | cut -d'.' -f1)
AKS_NAME=$(terraform output -raw aks_cluster_name)
RG_NAME=$(terraform output -raw resource_group_name)

# Add to GitHub secrets manually or via CLI
```

### Step 4: Enable Workflows

Push workflows to GitHub:
```bash
git add .github/workflows/
git commit -m "Add CI/CD workflows"
git push origin main
```

Workflows will automatically run on next push!

---

## Workflow Execution

### Viewing Workflow Runs

1. Go to **GitHub Repository → Actions**
2. Select a workflow from the left sidebar
3. Click on a specific run to see details
4. Expand steps to view logs

### Manual Workflow Trigger

Some workflows support manual execution:

1. Go to **Actions** tab
2. Select workflow (e.g., "Terraform Apply")
3. Click **"Run workflow"** button
4. Select branch
5. Click **"Run workflow"**

---

## Pipeline Flow Diagrams

### Terraform Deployment Flow

```
┌───────────────┐
│  Push Code    │
│   (main)      │
└───────┬───────┘
        │
        ▼
┌───────────────┐
│ Security Scan │
│   (Checkov)   │
└───────┬───────┘
        │
        ├─── Pass ───┐
        │            ▼
        │    ┌───────────────┐
        │    │Terraform Init │
        │    └───────┬───────┘
        │            │
        │            ▼
        │    ┌───────────────┐
        │    │Terraform Plan │
        │    └───────┬───────┘
        │            │
        │            ▼
        │    ┌───────────────┐
        │    │Terraform Apply│
        │    └───────┬───────┘
        │            │
        │            ▼
        │    ┌───────────────┐
        │    │   Deployed    │
        │    └───────────────┘
        │
        └─── Fail ───▶ ❌ Stop
```

### Application Deployment Flow

```
┌───────────────┐
│  Push Code    │
│   (main)      │
└───────┬───────┘
        │
        ▼
┌───────────────┐
│  Build Image  │
│   (Docker)    │
└───────┬───────┘
        │
        ▼
┌───────────────┐
│ Security Scan │
│   (Trivy)     │
└───────┬───────┘
        │
        ├─── Continue (warnings) ───┐
        │                           ▼
        │                   ┌───────────────┐
        │                   │ Push to ACR   │
        │                   └───────┬───────┘
        │                           │
        │                           ▼
        │                   ┌───────────────┐
        │                   │Get AKS Creds  │
        │                   └───────┬───────┘
        │                           │
        │                           ▼
        │                   ┌───────────────┐
        │                   │Deploy to K8s  │
        │                   └───────┬───────┘
        │                           │
        │                           ▼
        │                   ┌───────────────┐
        │                   │ Health Check  │
        │                   └───────┬───────┘
        │                           │
        │                           ▼
        │                   ┌───────────────┐
        │                   │   Success ✅  │
        │                   └───────────────┘
        │
        └─── Critical Fail ───▶ ❌ Stop
```

---

## Best Practices

### 1. Branch Protection Rules

Configure in: **Settings → Branches → Add rule**

**Recommended rules for `main` branch:**
- ✅ Require pull request reviews (1 approver)
- ✅ Require status checks to pass
  - Terraform Security Scan
  - Build job
- ✅ Require branches to be up to date
- ✅ Require conversation resolution
- ✅ Do not allow bypassing

### 2. Secret Management

**Never commit secrets to Git:**
- Use GitHub Secrets for sensitive data
- Use Azure Key Vault for application secrets
- Rotate secrets regularly
- Use managed identities when possible

### 3. Testing Strategy

**Pre-deployment:**
- Terraform validation
- Security scanning (Checkov)
- Container scanning (Trivy)
- Linting and formatting

**Post-deployment:**
- Health checks
- Smoke tests
- Integration tests (optional)
- Load tests (optional)

### 4. Rollback Strategy

**Automatic Rollback:**
```bash
# If health checks fail, rollback to previous version
kubectl rollout undo deployment/backend-api -n microservice
```

**Manual Rollback:**
```bash
# View rollout history
kubectl rollout history deployment/backend-api -n microservice

# Rollback to specific revision
kubectl rollout undo deployment/backend-api -n microservice --to-revision=2
```

### 5. Deployment Strategies

**Current:** Rolling Update
- Zero-downtime deployments
- Gradual pod replacement
- Automatic rollback on failure

**Alternative Strategies:**
- **Blue-Green:** Switch between two environments
- **Canary:** Gradual traffic shift to new version
- **A/B Testing:** Route traffic based on rules

---

## Monitoring Deployments

### GitHub Actions Monitoring

**View in GitHub:**
- Actions tab shows all workflow runs
- Drill down into specific jobs
- View logs in real-time
- Download artifacts

**Notifications:**
- Email on workflow failure
- Slack integration (optional)
- Microsoft Teams integration (optional)

### Kubernetes Deployment Monitoring

```bash
# Watch deployment status
kubectl rollout status deployment/backend-api -n microservice

# View deployment events
kubectl describe deployment backend-api -n microservice

# Check pod logs
kubectl logs -n microservice -l app=backend-api --tail=100 -f

# View rollout history
kubectl rollout history deployment/backend-api -n microservice
```

### Prometheus Alerts

Configure alerts for:
- High error rates
- Increased latency
- Pod crashes
- Resource exhaustion

---

## Troubleshooting

### Common Issues

**1. Workflow Fails: "Azure Login Failed"**

**Solution:**
```bash
# Verify service principal credentials
az login --service-principal \
  -u <client-id> \
  -p <client-secret> \
  --tenant <tenant-id>

# Check role assignments
az role assignment list --assignee <client-id>
```

**2. Workflow Fails: "ACR Login Failed"**

**Solution:**
```bash
# Verify ACR exists
az acr list -o table

# Check ACR permissions
az role assignment list --scope /subscriptions/<sub-id>/resourceGroups/<rg>/providers/Microsoft.ContainerRegistry/registries/<acr-name>
```

**3. Deployment Fails: "ImagePullBackOff"**

**Solution:**
```bash
# Check if image exists in ACR
az acr repository list --name <acr-name>

# Verify AKS has ACR pull permissions
az aks check-acr --resource-group <rg> --name <aks-name> --acr <acr-name>.azurecr.io
```

**4. Health Check Fails**

**Solution:**
```bash
# Check if pods are running
kubectl get pods -n microservice

# Check service
kubectl get svc -n microservice

# Test health endpoint internally
kubectl run curl --image=curlimages/curl -it --rm -- curl http://backend-api.microservice/health
```

---

## Advanced Configuration

### Caching

**Docker Build Caching:**
```yaml
- name: Build and push
  uses: docker/build-push-action@v5
  with:
    cache-from: type=registry,ref=<acr>.azurecr.io/backend-api:buildcache
    cache-to: type=registry,ref=<acr>.azurecr.io/backend-api:buildcache,mode=max
```

**Terraform State Caching:**
```yaml
- name: Cache Terraform
  uses: actions/cache@v3
  with:
    path: terraform/.terraform
    key: ${{ runner.os }}-terraform-${{ hashFiles('terraform/.terraform.lock.hcl') }}
```

### Matrix Builds

Deploy to multiple environments:
```yaml
strategy:
  matrix:
    environment: [dev, staging, prod]

steps:
  - name: Deploy to ${{ matrix.environment }}
    run: |
      kubectl apply -f k8s/${{ matrix.environment }}/
```

### Approval Gates

Require manual approval for production:
```yaml
jobs:
  deploy-prod:
    environment:
      name: production
      url: https://api.example.com
    runs-on: ubuntu-latest
    steps:
      - name: Deploy
        run: echo "Deploying to production"
```

Configure in: **Settings → Environments → production → Required reviewers**

---

## Security Considerations

### 1. Container Image Scanning

**Trivy scans for:**
- Known vulnerabilities (CVEs)
- Misconfigurations
- Secrets in images
- License compliance

**View results:**
- GitHub Security tab → Code scanning
- Workflow artifacts

### 2. Infrastructure Scanning

**Checkov validates:**
- Security best practices
- Compliance standards (CIS, NIST)
- Resource configurations
- Network policies

### 3. Secrets Scanning

**GitHub Advanced Security:**
- Enable secret scanning
- Push protection
- Dependency scanning
- Code scanning

---

## Continuous Improvement

### Metrics to Track

1. **Deployment Frequency:** How often deployments occur
2. **Lead Time:** Time from commit to production
3. **Mean Time to Recovery:** Time to recover from failures
4. **Change Failure Rate:** Percentage of deployments causing failures

### Optimization Opportunities

1. Parallelize independent jobs
2. Optimize Docker build with multi-stage builds
3. Use smaller base images
4. Implement automated testing
5. Add deployment previews for PRs
6. Implement GitOps with Argo CD

---

## References

- [GitHub Actions Documentation](https://docs.github.com/actions)
- [Azure DevOps CLI](https://docs.microsoft.com/cli/azure/)
- [Docker Build Best Practices](https://docs.docker.com/develop/dev-best-practices/)
- [Kubernetes Deployment Strategies](https://kubernetes.io/docs/concepts/workloads/controllers/deployment/)
