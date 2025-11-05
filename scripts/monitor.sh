#!/bin/bash

# AKS Microservice Project - Monitoring Access Script
# Provides easy access to monitoring tools

set -e

echo "📊 AKS Microservice Monitoring"
echo "==============================="
echo ""

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

print_success() {
    echo -e "${GREEN}✓ $1${NC}"
}

print_info() {
    echo -e "${CYAN}ℹ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠ $1${NC}"
}

# Check if monitoring namespace exists
if ! kubectl get namespace monitoring &> /dev/null; then
    print_warning "Monitoring namespace not found"
    echo ""
    read -p "Install monitoring stack? (y/n): " -n 1 -r
    echo ""
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        echo "Installing kube-prometheus-stack..."

        helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
        helm repo update

        kubectl create namespace monitoring

        helm install prometheus prometheus-community/kube-prometheus-stack \
          -f ../monitoring/prometheus-values.yaml \
          -n monitoring

        echo ""
        print_success "Monitoring stack installed!"
        echo "Waiting for pods to be ready..."
        kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=grafana -n monitoring --timeout=300s
    else
        exit 0
    fi
fi

echo ""
echo "Available monitoring tools:"
echo ""
echo "1. Grafana (Dashboards)"
echo "2. Prometheus (Metrics)"
echo "3. Alertmanager (Alerts)"
echo "4. View Application Logs"
echo "5. Get Grafana Password"
echo "6. Check Prometheus Targets"
echo "0. Exit"
echo ""

read -p "Select an option: " -n 1 -r
echo ""
echo ""

case $REPLY in
    1)
        echo "🎨 Accessing Grafana..."
        GRAFANA_PASSWORD=$(kubectl get secret -n monitoring prometheus-grafana -o jsonpath="{.data.admin-password}" | base64 --decode)

        echo ""
        print_info "Grafana Credentials:"
        echo "  Username: admin"
        echo "  Password: $GRAFANA_PASSWORD"
        echo ""
        print_info "Starting port-forward to Grafana..."
        echo "  Access at: http://localhost:3000"
        echo ""
        echo "Press Ctrl+C to stop port-forwarding"
        echo ""

        kubectl port-forward -n monitoring svc/prometheus-grafana 3000:80
        ;;

    2)
        echo "📈 Accessing Prometheus..."
        echo ""
        print_info "Starting port-forward to Prometheus..."
        echo "  Access at: http://localhost:9090"
        echo ""
        echo "Press Ctrl+C to stop port-forwarding"
        echo ""

        kubectl port-forward -n monitoring svc/prometheus-kube-prometheus-prometheus 9090:9090
        ;;

    3)
        echo "🔔 Accessing Alertmanager..."
        echo ""
        print_info "Starting port-forward to Alertmanager..."
        echo "  Access at: http://localhost:9093"
        echo ""
        echo "Press Ctrl+C to stop port-forwarding"
        echo ""

        kubectl port-forward -n monitoring svc/prometheus-kube-prometheus-alertmanager 9093:9093
        ;;

    4)
        echo "📋 Application Logs:"
        echo ""
        kubectl logs -n microservice -l app=backend-api --tail=100 -f
        ;;

    5)
        echo "🔐 Grafana Password:"
        echo ""
        GRAFANA_PASSWORD=$(kubectl get secret -n monitoring prometheus-grafana -o jsonpath="{.data.admin-password}" | base64 --decode)
        echo "  Username: admin"
        echo "  Password: $GRAFANA_PASSWORD"
        echo ""
        ;;

    6)
        echo "🎯 Checking Prometheus Targets..."
        echo ""
        print_info "Opening Prometheus targets page..."
        echo "Starting port-forward..."
        echo ""

        # Start port-forward in background
        kubectl port-forward -n monitoring svc/prometheus-kube-prometheus-prometheus 9090:9090 &
        PF_PID=$!

        sleep 3

        # Open browser (works on macOS and Linux)
        if command -v open &> /dev/null; then
            open "http://localhost:9090/targets"
        elif command -v xdg-open &> /dev/null; then
            xdg-open "http://localhost:9090/targets"
        else
            echo "Open manually: http://localhost:9090/targets"
        fi

        echo ""
        echo "Press Enter to stop port-forwarding..."
        read

        kill $PF_PID
        ;;

    0)
        echo "Goodbye!"
        exit 0
        ;;

    *)
        echo "Invalid option"
        exit 1
        ;;
esac
