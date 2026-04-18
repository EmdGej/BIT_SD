#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="logging-system"

ISTIO_PROFILE="${ISTIO_PROFILE:-demo}"

echo "==> (Istio) Installing Istio service mesh (istiod + ingressgateway)"
if command -v istioctl >/dev/null 2>&1; then
  kubectl get ns istio-system >/dev/null 2>&1 || kubectl create ns istio-system
  istioctl install -y --set profile="${ISTIO_PROFILE}"

  kubectl rollout status deployment/istiod -n istio-system --timeout=300s
  kubectl rollout status deployment/istio-ingressgateway -n istio-system --timeout=300s
else
  echo "WARNING: istioctl not found. Skipping Istio install."
  echo "To make deploy fully automatic, install istioctl."
fi

echo "==> Applying namespace"
kubectl apply -f k8s/namespace.yaml

echo "==> (Istio) Enabling sidecar injection for namespace ${NAMESPACE}"
kubectl apply -f k8s/istio/namespace-label.yaml

echo "==> Applying ConfigMap"
kubectl apply -f k8s/configmap.yaml

echo "==> Applying Deployment"
kubectl apply -f k8s/deployment.yaml
kubectl rollout status deployment/custom-app -n ${NAMESPACE} --timeout=180s

echo "==> (Istio) Restarting custom-app to ensure istio-proxy sidecar is injected"
kubectl rollout restart deployment/custom-app -n ${NAMESPACE}
kubectl rollout status deployment/custom-app -n ${NAMESPACE} --timeout=180s

echo "==> Applying Service"
kubectl apply -f k8s/service.yaml

echo "==> Applying DaemonSet"
kubectl apply -f k8s/daemonset.yaml
kubectl rollout status daemonset/log-agent -n ${NAMESPACE} --timeout=180s

echo "==> Applying CronJob"
kubectl apply -f k8s/cronjob.yaml

echo "==> Applying Headless Service"
kubectl apply -f k8s/headless-service.yaml

echo "==> Applying LogReadAll"
kubectl apply -f k8s/log-read-all.yaml

echo "==> (Istio) Applying Gateway"
kubectl apply -f k8s/istio/gateway.yaml

echo "==> (Istio) Applying VirtualService"
kubectl apply -f k8s/istio/virtualservice.yaml

echo "==> (Istio) Applying DestinationRule"
kubectl apply -f k8s/istio/destinationrule-custom-app.yaml

echo "==> (Istio) Ingress service info (minikube: run 'minikube tunnel' in another terminal)"
kubectl -n istio-system get svc istio-ingressgateway -o wide || true

echo "==> Resources in ${NAMESPACE}:"
kubectl get all -n ${NAMESPACE}

echo
echo "Done."
echo "Old test (still works):"
echo "  kubectl port-forward svc/custom-app-service -n ${NAMESPACE} 8080:80"
echo
echo "Istio test on minikube:"
echo "  1) In another terminal run: minikube tunnel"
echo "  2) export INGRESS_IP=\$(kubectl -n istio-system get svc istio-ingressgateway -o jsonpath='{.status.loadBalancer.ingress[0].ip}')"
echo "  3) curl -i http://\$INGRESS_IP/status"
echo "  4) curl -i http://\$INGRESS_IP/wrong  # expected 404"
echo "  5) time curl -i -X POST http://\$INGRESS_IP/log -H 'Content-Type: application/json' -d '{\"message\":\"test\"}'"
