#!/bin/bash

# AKS Microservice Project - Cleanup Script
# Destroys all Azure resources

set -e

echo "🧹 AKS Microservice Project Cleanup"
echo "===================================="
echo ""

# Colors
RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
NC='\033[0m'

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_warning "This will destroy ALL resources created by Terraform!"
echo ""
echo "This includes:"
echo "  - AKS Cluster"
echo "  - Container Registry"
echo "  - Virtual Network"
echo "  - Key Vault"
echo "  - All associated resources"
echo ""

read -p "Are you sure you want to continue? Type 'yes' to confirm: " -r
echo ""

if [ "$REPLY" != "yes" ]; then
    print_success "Cleanup cancelled"
    exit 0
fi

# Delete Kubernetes resources first
echo "🗑️  Deleting Kubernetes resources..."

if kubectl get namespace microservice &> /dev/null; then
    kubectl delete namespace microservice
    print_success "Deleted microservice namespace"
else
    print_warning "Microservice namespace not found"
fi

if kubectl get namespace monitoring &> /dev/null; then
    echo "Deleting monitoring namespace..."
    read -p "Delete monitoring namespace? (y/n): " -n 1 -r
    echo ""
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        kubectl delete namespace monitoring
        print_success "Deleted monitoring namespace"
    fi
else
    print_warning "Monitoring namespace not found"
fi

echo ""
echo "🏗️  Destroying Terraform infrastructure..."
cd terraform

if [ ! -f terraform.tfstate ]; then
    print_error "Terraform state not found. Nothing to destroy."
    exit 1
fi

# Show what will be destroyed
terraform plan -destroy

echo ""
read -p "Proceed with destruction? Type 'yes' to confirm: " -r
echo ""

if [ "$REPLY" != "yes" ]; then
    print_success "Destruction cancelled"
    exit 0
fi

# Destroy infrastructure
terraform destroy -auto-approve

print_success "All resources destroyed"

echo ""
echo "💰 Cost Savings:"
echo "  You will no longer be charged for these resources."
echo ""
echo "⚠️  Note: Some resources may have soft-delete enabled and"
echo "   will be permanently deleted after the retention period."
echo ""

print_success "Cleanup complete!"

cd ..
