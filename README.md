# azure-payments-platform

![app-ci](https://github.com/Deepthi-1304/azure-payments-platform/actions/workflows/app-ci.yml/badge.svg)

A personal lab project: a small **idempotent payments API** running on **Azure Kubernetes Service**, built the way a regulated team would build it: private networking, no stored secrets, infrastructure as code, CI that runs on every change, a deploy pipeline that tests, builds, deploys and smoke-tests each versioned release, and alerts with runbooks.

> This is a learning project built on my own Azure subscription with fictional data. It is not connected to any employer's systems or code.

## What it demonstrates

| Area | What is in the repo |
|---|---|
| API | FastAPI + PostgreSQL. `POST /payments` needs an `Idempotency-Key`; a retry returns the original result instead of charging twice. Amounts are integer cents. |
| Infrastructure as code | Terraform modules: network, monitoring, acr, keyvault, aks, database, identity, alerts. Separate `dev` / `prod` environments with separate remote state. |
| Kubernetes | Helm chart with probes, resource limits, non-root + read-only filesystem, rolling updates with zero unavailable, PodDisruptionBudget, HPA (prod), NGINX Ingress. |
| Security | Entra ID + Azure RBAC on AKS (local accounts off), workload identity (no client secrets), Key Vault via CSI driver, PostgreSQL reachable only from the AKS subnet (private DNS, NSG), ACR admin user off, GitHub to Azure via OIDC. |
| CI/CD | GitHub Actions: app CI (lint, tests, image build) on every change. A deploy workflow, triggered by version tags, runs the tests, pushes the image to ACR, deploys with Helm, smoke-tests the result and publishes a GitHub Release. It logs in to Azure with OIDC, so no passwords are stored. Verified with v1.0.0. The Terraform-plan workflow is written but not yet exercised, and infrastructure is still applied from my machine. |
| Operations | Alerts (crash loops, node CPU, DB CPU/storage), budget alerts, runbooks, decision records. |

## Layout

```
app/                 FastAPI service, tests, Dockerfile
infra/modules/       Reusable Terraform modules
infra/environments/  dev and prod root modules (own state each)
helm/payments-api/   Helm chart + per-environment values
.github/workflows/   app-ci, terraform-plan, deploy
scripts/             bootstrap (state + OIDC), ingress install, smoke test
docs/                architecture, deployment guide, runbooks, decisions
```

## Run the API locally (no Azure needed)

```bash
cd app
python -m venv .venv && source .venv/bin/activate
pip install -r requirements-dev.txt
pytest -q                      # 11 tests, including a concurrent same-key race
uvicorn app.main:app --port 8080   # uses a local SQLite file unless DATABASE_URL is set
```

```bash
curl -i -X POST localhost:8080/payments -H 'content-type: application/json' \
  -H 'Idempotency-Key: demo-0001' \
  -d '{"from_account":"A-1","to_account":"B-2","amount_cents":2500,"currency":"CAD"}'
# repeat the same command: 200 + Idempotent-Replay: true, same payment id
# change the body, keep the key: 409
```

## Deploy to Azure

See [docs/deployment-guide.md](docs/deployment-guide.md). Dev runs a small AKS node, PostgreSQL and Log Analytics, which cost money while they exist (I have not priced it: check the Azure pricing calculator for your region). A budget alert is created, but run `terraform destroy` when you are done.


## Verification

What I ran, and what happened:

| Check | Result |
|---|---|
| `pytest` | 11 passed, including a concurrent same-key race |
| `ruff check` and `ruff format --check` | clean |
| `docker build` | succeeds; container runs as non-root (UID 10001) |
| `terraform validate` (dev, prod) | valid; caught and fixed a missing `tenant_id` on the AKS Entra ID block |
| `helm lint`, `helm template` | clean; caught and fixed an annotation indentation bug |
| `terraform apply` (dev) on a personal Azure free-trial subscription | 31 resources created; needed fixes for VM size availability, a subnet service endpoint, and metric alert validation |
| Helm deploy | pod `1/1 Running`: Key Vault secret via workload identity, private PostgreSQL connection |
| Smoke test through the ingress | 201, then 200 with `Idempotent-Replay: true`, then 409, as designed |
| Ingress IP allow-list | requests from another network got 403 |
| Failed-release exercise | bad image tag: the old pod kept serving, cause found in pod Events, recovered with `helm rollback` |
| Log Analytics | container logs and pod inventory arrive |
| GitHub Actions deploy pipeline (tag `v1.0.0`) | test, build, deploy-dev and release all green. Image pushed to ACR, Helm upgrade, then the smoke test through `kubectl port-forward`: 201, then 200 with `Idempotent-Replay: true`, then 409. The GitHub Release was created automatically. Dev only. The first run failed at the Azure login step (see Known issues) |

### Not verified
- The Terraform-plan workflow: written, never run. Infrastructure is applied from my machine, not by the pipeline.
- The pipeline's smoke test goes through a port-forward, so it does not exercise the ingress or the IP allow-list. I tested those by hand.
- Alerts firing end to end. The alert rules exist and resolve to real metrics.
- The prod environment: validated, never applied.
- HTTPS (not implemented).

### Known issues
- The first pipeline run failed at the Azure login step. GitHub's OIDC token subject included the numeric owner and repo IDs, so the federated credentials that `bootstrap.sh` created with the plain `repo:owner/name` subject did not match. I added a credential with the exact subject for the `dev` environment. `bootstrap.sh` still creates the old format and needs updating, and the plan and prod credentials need the same fix.
- `parent_id` on the federated credential gives a provider deprecation warning (renamed in azurerm v5).
- The crash-loop alert query was widened to include image-pull failures after I found the original did not cover them. That change is untested.
- `Standard_B2s` was not available on my subscription, so the dev default is `Standard_D2s_v7`.