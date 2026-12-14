# Runbook: 502 / 503 from the ingress

1. Pods ready? `kubectl -n payments get pods`. Zero ready pods means NGINX has no backends (503). Readiness depends on the DB, so a DB problem looks like an ingress problem.
2. Endpoints present? `kubectl -n payments get endpoints payments-api`. Empty means the Service selector does not match pod labels or no pod is ready.
3. Ingress correct? `kubectl -n payments describe ingress payments-api` (class `nginx`, backend service/port).
4. Controller healthy? `kubectl -n ingress-nginx get pods`; `kubectl -n ingress-nginx logs deploy/ingress-nginx-controller --tail=100`.
5. Test inside the cluster to split the problem: `kubectl -n payments run curl --rm -it --image=curlimages/curl --restart=Never -- curl -s payments-api/health`. Works inside but not outside: ingress/LB. Fails inside: app/Service.
6. If the load balancer shows unhealthy backends, re-run `scripts/install-cluster-addons.sh` (sets the health probe path).
