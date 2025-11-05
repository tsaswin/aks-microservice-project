# Security Documentation

Comprehensive security guidelines and best practices for the AKS microservice project.

---

## Overview

This project implements multiple layers of security following defense-in-depth principles:

1. **Infrastructure Security** - Network, identity, and resource protection
2. **Container Security** - Image scanning and runtime security
3. **Application Security** - Code security and secrets management
4. **CI/CD Security** - Pipeline security and automated scanning

---

## Security Architecture

```
┌─────────────────────────────────────────────────────┐
│              Security Layers                        │
│                                                     │
│  ┌──────────────────────────────────────────────┐  │
│  │  Layer 5: Application Security               │  │
│  │  - Code scanning                             │  │
│  │  - Dependency management                     │  │
│  │  - Secrets management                        │  │
│  └──────────────────────────────────────────────┘  │
│  ┌──────────────────────────────────────────────┐  │
│  │  Layer 4: Container Security                 │  │
│  │  - Image scanning (Trivy)                    │  │
│  │  - Non-root containers                       │  │
│  │  - Security contexts                         │  │
│  └──────────────────────────────────────────────┘  │
│  ┌──────────────────────────────────────────────┐  │
│  │  Layer 3: Kubernetes Security                │  │
│  │  - RBAC                                      │  │
│  │  - Network policies                          │  │
│  │  - Pod security standards                    │  │
│  └──────────────────────────────────────────────┘  │
│  ┌──────────────────────────────────────────────┐  │
│  │  Layer 2: Infrastructure Security            │  │
│  │  - Network segmentation                      │  │
│  │  - NSG rules                                 │  │
│  │  - Managed identities                        │  │
│  └──────────────────────────────────────────────┘  │
│  ┌──────────────────────────────────────────────┐  │
│  │  Layer 1: IaC Security                       │  │
│  │  - Terraform scanning (Checkov)              │  │
│  │  - Policy enforcement                        │  │
│  │  - Configuration validation                  │  │
│  └──────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────┘
```

---

## Terraform Security Scanning

### Checkov Integration

**What Checkov Checks:**
- Security misconfigurations
- Compliance violations (CIS, NIST, PCI-DSS)
- Best practice violations
- Resource configurations

**Running Checkov:**

```bash
# Basic scan
cd terraform
checkov -d .

# Generate JSON report
checkov -d . --output json --output-file-path ../scan-results/

# Scan with specific framework
checkov -d . --framework terraform

# Skip specific checks
checkov -d . --skip-check CKV_AZURE_4

# Use baseline file
checkov -d . --baseline .checkov.baseline
```

### Common Findings and Remediation

**1. Storage Account Without HTTPS**
```hcl
# ❌ Before
resource "azurerm_storage_account" "example" {
  name = "example"
  # ...
}

# ✅ After
resource "azurerm_storage_account" "example" {
  name                     = "example"
  enable_https_traffic_only = true
  min_tls_version          = "TLS1_2"
}
```

**2. AKS Without RBAC**
```hcl
# ❌ Before
resource "azurerm_kubernetes_cluster" "main" {
  # ...
}

# ✅ After (already implemented)
resource "azurerm_kubernetes_cluster" "main" {
  azure_active_directory_role_based_access_control {
    managed            = true
    azure_rbac_enabled = true
  }
}
```

**3. NSG With Permissive Rules**
```hcl
# ❌ Before
source_address_prefix = "*"

# ✅ After
source_address_prefixes = ["10.0.0.0/8", "172.16.0.0/12"]
```

### Security Scan Results

**Example Output:**
```
Passed checks: 45, Failed checks: 3, Skipped checks: 0

Check: CKV_AZURE_4: "Ensure AKS has RBAC enabled"
  PASSED for resource: azurerm_kubernetes_cluster.main

Check: CKV_AZURE_7: "Ensure AKS has network policy"
  PASSED for resource: azurerm_kubernetes_cluster.main

Check: CKV_AZURE_117: "Ensure AKS uses managed identities"
  PASSED for resource: azurerm_kubernetes_cluster.main
```

**Handling Failures:**
1. Review the finding
2. Assess the risk
3. Remediate or document exception
4. Re-scan to verify

---

## Container Security

### Image Scanning with Trivy

**What Trivy Detects:**
- OS vulnerabilities
- Language-specific vulnerabilities
- IaC misconfigurations
- Secrets in images
- License issues

**Running Trivy:**

```bash
# Scan local image
trivy image <acr-name>.azurecr.io/backend-api:latest

# Scan with severity filtering
trivy image --severity HIGH,CRITICAL <image>

# Generate JSON report
trivy image --format json --output results.json <image>

# Scan filesystem
trivy fs ./app/backend
```

**CI/CD Integration:**
```yaml
- name: Run Trivy scanner
  uses: aquasecurity/trivy-action@master
  with:
    image-ref: ${{ env.ACR_NAME }}.azurecr.io/backend-api:latest
    format: 'sarif'
    output: 'trivy-results.sarif'
```

### Dockerfile Security Best Practices

**✅ Implemented in Our Dockerfile:**

1. **Multi-stage Build**
   ```dockerfile
   FROM node:18-alpine AS builder
   # Build stage

   FROM node:18-alpine
   # Production stage (smaller)
   ```

2. **Non-root User**
   ```dockerfile
   RUN addgroup -g 1001 -S nodejs && \
       adduser -S nodejs -u 1001
   USER nodejs
   ```

3. **Minimal Base Image**
   ```dockerfile
   FROM node:18-alpine  # Alpine is smaller and more secure
   ```

4. **Health Checks**
   ```dockerfile
   HEALTHCHECK --interval=30s --timeout=3s \
     CMD node -e "require('http').get('http://localhost:8080/health'...)"
   ```

5. **Explicit Package Versions**
   ```json
   {
     "dependencies": {
       "express": "^4.18.2"  # Pinned version
     }
   }
   ```

---

## Kubernetes Security

### Pod Security

**Security Context Configuration:**

```yaml
# Pod-level security context
securityContext:
  runAsNonRoot: true
  runAsUser: 1001
  fsGroup: 1001
  seccompProfile:
    type: RuntimeDefault

# Container-level security context
containers:
- name: backend
  securityContext:
    allowPrivilegeEscalation: false
    readOnlyRootFilesystem: false  # Set to true if possible
    runAsNonRoot: true
    runAsUser: 1001
    capabilities:
      drop:
        - ALL
```

**Pod Security Standards:**

Apply to namespace:
```yaml
apiVersion: v1
kind: Namespace
metadata:
  name: microservice
  labels:
    pod-security.kubernetes.io/enforce: restricted
    pod-security.kubernetes.io/audit: restricted
    pod-security.kubernetes.io/warn: restricted
```

### RBAC Configuration

**Service Account for Application:**

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: backend-api
  namespace: microservice
---
apiVersion: rbac.authorization.k8s.io/v1
kind: Role
metadata:
  name: backend-api-role
  namespace: microservice
rules:
- apiGroups: [""]
  resources: ["configmaps", "secrets"]
  verbs: ["get", "list"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: backend-api-binding
  namespace: microservice
subjects:
- kind: ServiceAccount
  name: backend-api
roleRef:
  kind: Role
  name: backend-api-role
  apiGroup: rbac.authorization.k8s.io
```

**Apply to Deployment:**
```yaml
spec:
  template:
    spec:
      serviceAccountName: backend-api
```

### Network Policies

**Restrict Ingress:**

```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: backend-api-network-policy
  namespace: microservice
spec:
  podSelector:
    matchLabels:
      app: backend-api
  policyTypes:
  - Ingress
  - Egress
  ingress:
  - from:
    - namespaceSelector:
        matchLabels:
          name: microservice
    - namespaceSelector:
        matchLabels:
          name: monitoring
    ports:
    - protocol: TCP
      port: 8080
  egress:
  - to:
    - namespaceSelector: {}
    ports:
    - protocol: TCP
      port: 443  # HTTPS
    - protocol: TCP
      port: 53   # DNS
    - protocol: UDP
      port: 53   # DNS
```

---

## Secrets Management

### Azure Key Vault Integration

**Store Secrets:**

```bash
# Create secret in Key Vault
az keyvault secret set \
  --vault-name <vault-name> \
  --name db-password \
  --value "SuperSecretPassword123!"

# List secrets
az keyvault secret list --vault-name <vault-name>
```

**Access from AKS (CSI Driver):**

1. **Install CSI Driver:**
```bash
helm repo add csi-secrets-store-provider-azure \
  https://azure.github.io/secrets-store-csi-driver-provider-azure/charts

helm install csi csi-secrets-store-provider-azure/csi-secrets-store-provider-azure \
  --namespace kube-system
```

2. **Create SecretProviderClass:**
```yaml
apiVersion: secrets-store.csi.x-k8s.io/v1
kind: SecretProviderClass
metadata:
  name: azure-keyvault
  namespace: microservice
spec:
  provider: azure
  parameters:
    usePodIdentity: "false"
    useVMManagedIdentity: "true"
    userAssignedIdentityID: "<managed-identity-client-id>"
    keyvaultName: "<vault-name>"
    tenantId: "<tenant-id>"
    objects: |
      array:
        - |
          objectName: db-password
          objectType: secret
          objectVersion: ""
  secretObjects:
  - secretName: app-secrets
    type: Opaque
    data:
    - objectName: db-password
      key: DB_PASSWORD
```

3. **Mount in Pod:**
```yaml
spec:
  containers:
  - name: backend
    volumeMounts:
    - name: secrets
      mountPath: "/mnt/secrets"
      readOnly: true
  volumes:
  - name: secrets
    csi:
      driver: secrets-store.csi.k8s.io
      readOnly: true
      volumeAttributes:
        secretProviderClass: "azure-keyvault"
```

### Kubernetes Secrets

**Create Secret:**
```bash
kubectl create secret generic app-secrets \
  --from-literal=api-key=your-api-key \
  -n microservice
```

**Use in Pod:**
```yaml
containers:
- name: backend
  env:
  - name: API_KEY
    valueFrom:
      secretKeyRef:
        name: app-secrets
        key: api-key
```

**⚠️ Important:**
- Never commit secrets to Git
- Use `.gitignore` for sensitive files
- Rotate secrets regularly
- Use RBAC to restrict secret access

---

## Application Security

### Dependency Scanning

**Check for Vulnerabilities:**

```bash
# NPM audit
cd app/backend
npm audit

# Fix vulnerabilities
npm audit fix

# Force fix (may break compatibility)
npm audit fix --force
```

**GitHub Dependabot:**

Enable in: **Settings → Security → Dependabot alerts**

Creates automatic PRs for vulnerable dependencies.

### Code Security

**Static Analysis:**

```bash
# Install ESLint with security plugin
npm install --save-dev eslint eslint-plugin-security

# Run security checks
npx eslint --plugin security .
```

**Security Headers:**

Add to Express app:
```javascript
const helmet = require('helmet');

app.use(helmet());  // Sets various HTTP headers
app.use(helmet.contentSecurityPolicy());
app.use(helmet.hsts());
app.use(helmet.noSniff());
```

**Input Validation:**

```javascript
const { body, validationResult } = require('express-validator');

app.post('/api/users',
  body('email').isEmail(),
  body('name').trim().isLength({ min: 1, max: 100 }),
  (req, res) => {
    const errors = validationResult(req);
    if (!errors.isEmpty()) {
      return res.status(400).json({ errors: errors.array() });
    }
    // Process request
  }
);
```

**Rate Limiting:**

```javascript
const rateLimit = require('express-rate-limit');

const limiter = rateLimit({
  windowMs: 15 * 60 * 1000, // 15 minutes
  max: 100 // limit each IP to 100 requests per windowMs
});

app.use(limiter);
```

---

## CI/CD Security

### GitHub Actions Security

**Secret Management:**
- Use GitHub Secrets (never hardcode)
- Limit secret scope to specific environments
- Use short-lived tokens when possible

**Workflow Security:**

```yaml
# Restrict workflow permissions
permissions:
  contents: read
  packages: write

# Use specific action versions
uses: actions/checkout@v4  # Pin to major version

# Use OIDC for Azure authentication (more secure than service principal)
- uses: azure/login@v1
  with:
    client-id: ${{ secrets.AZURE_CLIENT_ID }}
    tenant-id: ${{ secrets.AZURE_TENANT_ID }}
    subscription-id: ${{ secrets.AZURE_SUBSCRIPTION_ID }}
```

**Branch Protection:**
- Require PR reviews
- Require status checks
- Restrict who can push to main
- Require signed commits

---

## Monitoring and Incident Response

### Security Monitoring

**Enable Azure Defender:**
```bash
az security pricing create \
  --name KubernetesService \
  --tier standard
```

**Monitor for:**
- Failed authentication attempts
- Unusual API calls
- Container escapes
- Privilege escalation
- Network anomalies

**Prometheus Alerts:**

```yaml
- alert: SuspiciousActivity
  expr: rate(http_requests_total{status_code="401"}[5m]) > 10
  for: 5m
  annotations:
    summary: "High rate of failed authentication"

- alert: PrivilegeEscalation
  expr: kube_pod_container_status_privileged > 0
  annotations:
    summary: "Privileged container detected"
```

### Incident Response

**If Security Incident Detected:**

1. **Identify:** What happened?
2. **Contain:** Isolate affected resources
3. **Eradicate:** Remove threat
4. **Recover:** Restore services
5. **Lessons Learned:** Document and improve

**Quick Response Commands:**

```bash
# Delete compromised pod
kubectl delete pod <pod-name> -n microservice

# Scale deployment to 0 (emergency stop)
kubectl scale deployment backend-api --replicas=0 -n microservice

# Check logs
kubectl logs <pod-name> -n microservice --previous

# Get events
kubectl get events -n microservice --sort-by='.lastTimestamp'

# Network isolation
kubectl apply -f deny-all-network-policy.yaml
```

---

## Compliance

### CIS Benchmarks

The project aligns with CIS Kubernetes Benchmark:
- ✅ RBAC enabled
- ✅ Network policies configured
- ✅ Pod security contexts
- ✅ Audit logging enabled
- ✅ Secrets encrypted at rest

### GDPR Considerations

If handling EU data:
- Implement data encryption
- Enable audit logging
- Data retention policies
- Right to be forgotten
- Data portability

---

## Security Checklist

### Infrastructure
- [ ] Terraform security scan passing
- [ ] Network policies configured
- [ ] NSG rules restrictive
- [ ] Managed identities used
- [ ] Private endpoints (production)
- [ ] Log Analytics enabled

### Container
- [ ] Images scanned with Trivy
- [ ] No HIGH/CRITICAL vulnerabilities
- [ ] Non-root containers
- [ ] Minimal base images
- [ ] Health checks configured

### Kubernetes
- [ ] RBAC configured
- [ ] Pod security contexts set
- [ ] Network policies applied
- [ ] Resource limits defined
- [ ] Secrets properly managed

### Application
- [ ] Dependencies up to date
- [ ] Input validation implemented
- [ ] Rate limiting configured
- [ ] Security headers set
- [ ] Error handling proper

### CI/CD
- [ ] Secrets in GitHub Secrets
- [ ] Branch protection enabled
- [ ] Automated scanning
- [ ] Manual approval for prod
- [ ] Audit trail maintained

---

## Security Updates

**Regular Maintenance:**
- Weekly: Check for dependency updates
- Monthly: Review security scan results
- Quarterly: Penetration testing (production)
- Annually: Security audit

**Stay Informed:**
- Azure Security Center alerts
- CVE databases
- Kubernetes security announcements
- CNCF security bulletins

---

## References

- [OWASP Top 10](https://owasp.org/www-project-top-ten/)
- [CIS Kubernetes Benchmark](https://www.cisecurity.org/benchmark/kubernetes)
- [Azure Security Best Practices](https://docs.microsoft.com/azure/security/fundamentals/best-practices-and-patterns)
- [Kubernetes Security Documentation](https://kubernetes.io/docs/concepts/security/)
- [Checkov Documentation](https://www.checkov.io/1.Welcome/What%20is%20Checkov.html)
- [Trivy Documentation](https://aquasecurity.github.io/trivy/)
