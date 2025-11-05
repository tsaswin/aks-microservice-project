#!/bin/bash

# AKS Microservice Project - Setup Script
# This script helps automate the initial setup

set -e  # Exit on error

echo "🚀 AKS Microservice Project Setup"
echo "=================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Function to print colored output
print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

print_error() {
    echo -e "${RED}✗ $1${NC}"
}

# Check prerequisites
echo "Checking prerequisites..."

check_command() {
    if command -v $1 &> /dev/null; then
        print_success "$1 is installed"
        return 0
    else
        print_error "$1 is not installed"
        return 1
    fi
}

# Check all required tools
ALL_INSTALLED=true
check_command az || ALL_INSTALLED=false
check_command terraform || ALL_INSTALLED=false
check_command kubectl || ALL_INSTALLED=false
check_command helm || ALL_INSTALLED=false
check_command docker || ALL_INSTALLED=false
check_command checkov || ALL_INSTALLED=false

if [ "$ALL_INSTALLED" = false ]; then
    print_error "Please install missing tools before continuing"
    exit 1
fi

echo ""
echo "All prerequisites met!"
echo ""

# Azure Login
echo "Logging into Azure..."
if az account show &> /dev/null; then
    print_success "Already logged into Azure"
    az account show --query "{Name:name, SubscriptionId:id, TenantId:tenantId}" -o table
else
    az login
fi

echo ""
read -p "Is this the correct subscription? (y/n): " -n 1 -r
echo ""
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "Available subscriptions:"
    az account list --query "[].{Name:name, SubscriptionId:id}" -o table
    read -p "Enter subscription ID: " SUB_ID
    az account set --subscription "$SUB_ID"
    print_success "Subscription set"
fi

echo ""
echo "📝 Configuring Terraform variables..."

cd terraform

if [ ! -f terraform.tfvars ]; then
    cp terraform.tfvars.example terraform.tfvars
    print_success "Created terraform.tfvars from example"
    print_warning "Please edit terraform.tfvars with your values"
    read -p "Press enter to open editor..." -r
    ${EDITOR:-nano} terraform.tfvars
else
    print_success "terraform.tfvars already exists"
fi

echo ""
echo "🔐 Running security scan..."
checkov -d . --output cli
echo ""

read -p "Do you want to continue with Terraform deployment? (y/n): " -n 1 -r
echo ""
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    print_warning "Setup paused. Run 'terraform apply' manually when ready."
    exit 0
fi

echo ""
echo "🏗️  Initializing Terraform..."
terraform init

echo ""
echo "📋 Planning infrastructure..."
terraform plan -out=tfplan

echo ""
read -p "Apply this plan? (y/n): " -n 1 -r
echo ""
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo "🚀 Applying Terraform..."
    terraform apply tfplan

    echo ""
    print_success "Infrastructure deployed!"
    echo ""
    echo "Important outputs:"
    terraform output

    # Get AKS credentials
    echo ""
    echo "📦 Configuring kubectl..."
    RG_NAME=$(terraform output -raw resource_group_name)
    AKS_NAME=$(terraform output -raw aks_cluster_name)

    az aks get-credentials --resource-group "$RG_NAME" --name "$AKS_NAME" --overwrite-existing
    print_success "kubectl configured"

    echo ""
    kubectl get nodes

    echo ""
    print_success "Setup complete!"
    echo ""
    echo "Next steps:"
    echo "1. Build and push Docker image (see docs/SETUP.md)"
    echo "2. Deploy application to AKS"
    echo "3. Install monitoring stack"
    echo ""
fi

cd ..
