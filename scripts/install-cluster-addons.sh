#!/usr/bin/env bash
# Installs ingress-nginx once per cluster. Run after `az aks get-credentials` + kubelogin.
set -euo pipefail
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx >/dev/null
helm repo update >/dev/null
helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
  --namespace ingress-nginx --create-namespace \
  --set controller.service.externalTrafficPolicy=Local \
  --set controller.service.annotations."service\.beta\.kubernetes\.io/azure-load-balancer-health-probe-request-path"=/healthz \
  --atomic --wait
echo "Public IP (may take a minute):"
kubectl -n ingress-nginx get svc ingress-nginx-controller
