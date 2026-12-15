# Architecture

```
                 Internet
                    |
          Azure Load Balancer (public IP)
                    |
        ingress-nginx  (namespace ingress-nginx)
                    |  HTTP /payments, /health, /ready
         Service payments-api (ClusterIP)
                    |
        Pods payments-api  x N   (namespace payments)
          |  workload identity token         |  TCP 5432
          v                                  v
   Entra ID --> Key Vault (database-url)   PostgreSQL Flexible Server
                                            (private IP, delegated subnet,
                                             private DNS, NSG: AKS subnet only)

   Pods/nodes --> Container Insights --> Log Analytics --> alerts --> action group (email)
   ACR <-- image pulled by kubelet identity (AcrPull)
```

## Request flow (what happens on a payment)

1. Client sends `POST /payments` with an `Idempotency-Key` header.
2. NGINX Ingress routes by path to the `payments-api` Service; the Service picks a ready pod (readiness probe `/ready` checks the DB).
3. The API looks up the key. New key: insert the payment (the `UNIQUE` constraint is the real guard), return `201`. Same key and same body: return the stored result with `200` and `Idempotent-Replay: true`. Same key, different body: `409`.
4. Two simultaneous requests with the same key: one insert wins; the other hits the unique constraint, rolls back, and replays the winner's row.

## Secret flow

Terraform generates the DB password and writes the full connection URL to Key Vault as `database-url`. The pod's service account is federated to a user-assigned identity with *Key Vault Secrets User*. The CSI driver fetches the secret with that identity and syncs it to a Kubernetes Secret used as `DATABASE_URL`. No password is typed by a person or stored in GitHub.

## Environments

| | dev | prod |
|---|---|---|
| Nodes | 1-2 x D2s_v7 | 2-4 x D2s_v5 |
| AKS tier | Free | Standard (SLA) |
| ACR | Basic | Standard |
| DB | Burstable B1ms | General Purpose D2s_v3 |
| Key Vault purge protection | off (easy teardown) | on |
| State | `dev.tfstate` | `prod.tfstate` |
