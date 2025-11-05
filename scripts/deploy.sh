#!/bin/bash

# AKS Microservice Project - Deployment Script
# Builds and deploys the application to AKS

set -e

echo "🚀 AKS Microservice Application Deployment"
echo "=========================================="
echo ""

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

# Get configuration from Terraform
cd terraform

if [ ! -f terraform.tfstate ]; then
    print_error "Terraform state not found. Run setup.sh first."
    exit 1
fi

echo "📋 Getting configuration from Terraform..."
ACR_LOGIN_SERVER=$(terraform output -raw acr_login_server)
ACR_NAME=$(echo $ACR_LOGIN_SERVER | cut -d'.' -f1)
RG_NAME=$(terraform output -raw resource_group_name)
AKS_NAME=$(terraform output -raw aks_cluster_name)

print_success "Configuration loaded"
echo "  ACR: $ACR_LOGIN_SERVER"
echo "  AKS: $AKS_NAME"
echo ""

cd ..

# Login to ACR
echo "🔐 Logging into Azure Container Registry..."
az acr login --name "$ACR_NAME"
print_success "Logged into ACR"

# Build Docker image
echo ""
echo "🔨 Building Docker image..."
cd app/backend

IMAGE_TAG="${ACR_LOGIN_SERVER}/backend-api"
VERSION="${1:-latest}"

docker build -t "${IMAGE_TAG}:${VERSION}" .
print_success "Image built: ${IMAGE_TAG}:${VERSION}"

# Tag as latest if not already
if [ "$VERSION" != "latest" ]; then
    docker tag "${IMAGE_TAG}:${VERSION}" "${IMAGE_TAG}:latest"
    print_success "Tagged as latest"
fi

# Push to ACR
echo ""
echo "📤 Pushing image to ACR..."
docker push "${IMAGE_TAG}:${VERSION}"
if [ "$VERSION" != "latest" ]; then
    docker push "${IMAGE_TAG}:latest"
fi
print_success "Image pushed to ACR"

# Get AKS credentials
echo ""
echo "📦 Configuring kubectl..."
az aks get-credentials --resource-group "$RG_NAME" --name "$AKS_NAME" --overwrite-existing
print_success "kubectl configured"

# Update Kubernetes manifests
echo ""
echo "📝 Updating Kubernetes manifests..."
cd ../k8s

# Create a temporary copy with updated image name
for file in *.yaml; do
    sed "s|<ACR_NAME>|$ACR_NAME|g" "$file" > "/tmp/$file"
done

print_success "Manifests updated"

# Deploy to AKS
echo ""
echo "🚀 Deploying to AKS..."

kubectl apply -f /tmp/namespace.yaml
print_success "Namespace created"

kubectl apply -f /tmp/configmap.yaml
print_success "ConfigMap applied"

kubectl apply -f /tmp/deployment.yaml
print_success "Deployment applied"

kubectl apply -f /tmp/service.yaml
print_success "Service applied"

kubectl apply -f /tmp/hpa.yaml
print_success "HPA applied"

kubectl apply -f /tmp/servicemonitor.yaml
print_success "ServiceMonitor applied"

# Wait for rollout
echo ""
echo "⏳ Waiting for deployment to complete..."
kubectl rollout status deployment/backend-api -n microservice --timeout=5m
print_success "Deployment complete"

# Get deployment status
echo ""
echo "📊 Deployment Status:"
echo ""
kubectl get pods -n microservice
echo ""
kubectl get svc -n microservice

# Wait for external IP
echo ""
echo "⏳ Waiting for external IP (this may take a few minutes)..."
EXTERNAL_IP=""
for i in {1..30}; do
    EXTERNAL_IP=$(kubectl get svc backend-api -n microservice -o jsonpath='{.status.loadBalancer.ingress[0].ip}' 2>/dev/null || echo "")
    if [ -n "$EXTERNAL_IP" ]; then
        break
    fi
    echo -n "."
    sleep 10
done
echo ""

if [ -n "$EXTERNAL_IP" ]; then
    print_success "External IP assigned: $EXTERNAL_IP"

    # Health check
    echo ""
    echo "🏥 Running health check..."
    sleep 5  # Give it a moment to start

    if curl -sf "http://$EXTERNAL_IP/health" > /dev/null; then
        print_success "Health check passed!"
        echo ""
        echo "Application is accessible at:"
        echo "  http://$EXTERNAL_IP/"
        echo ""
        echo "Endpoints:"
        echo "  Health:  http://$EXTERNAL_IP/health"
        echo "  API:     http://$EXTERNAL_IP/api/users"
        echo "  Metrics: http://$EXTERNAL_IP/metrics"
    else
        print_warning "Health check failed. Application may still be starting..."
        echo "Check logs: kubectl logs -n microservice -l app=backend-api"
    fi
else
    print_warning "External IP not assigned yet. Check status with:"
    echo "  kubectl get svc backend-api -n microservice -w"
fi

echo ""
print_success "Deployment script complete!"

cd ../../
