# Deployment guide (your own Azure subscription)

You need: an Azure subscription you own, a GitHub account, and locally `az`, `terraform` (>= 1.6), `kubectl`, `helm`, `kubelogin`, `git`, `gh` (optional).

## 0. Verification: run these first

The infrastructure code was written without being able to run Terraform or Helm. Treat it as unverified until these pass:

```bash
terraform fmt -recursive infra
cd infra/environments/dev && terraform init -backend=false && terraform validate
cd ../prod && terraform init -backend=false && terraform validate
helm lint helm/payments-api -f helm/payments-api/values-dev.yaml \
  --set image.repository=x --set image.tag=y --set workloadIdentity.clientId=a \
  --set workloadIdentity.tenantId=b --set keyVault.name=c
helm template t helm/payments-api -f helm/payments-api/values-prod.yaml \
  --set image.repository=x --set image.tag=y --set workloadIdentity.clientId=a \
  --set workloadIdentity.tenantId=b --set keyVault.name=c --set ingress.host=example.com | kubectl apply --dry-run=client -f -
docker build -t payments-api:local app
```

Most likely fix-ups: azurerm 4.x renames some arguments between minor versions. If `validate` names an unknown argument, check that resource's page in the azurerm docs. Fix and commit.

## 1. Create the repo

```bash
cd azure-payments-platform
git init -b main && git add . && git commit -m "Initial commit"
gh repo create azure-payments-platform --private --source . --push   # or create it on github.com
```

Check `git status` shows no `terraform.tfvars`, `backend.hcl` or `*.tfstate`.

## 2. Bootstrap state and GitHub OIDC (one time)

```bash
az login && az account set --subscription "<your subscription>"
./scripts/bootstrap.sh <your-github-user>/azure-payments-platform
```

The script prints GitHub variables, backend settings and object IDs. Add the variables in **Settings > Secrets and variables > Actions > Variables**. Also add `ACR_NAME`, `AKS_RG`, `AKS_NAME`, `KEY_VAULT_NAME`, `WORKLOAD_CLIENT_ID` after step 3 (from `terraform output`).

Create GitHub environments `dev`, `dev-plan`, `prod`, `prod-plan`. Add yourself as a **required reviewer** on `prod`.

## 3. Create the dev infrastructure

```bash
cd infra/environments/dev
cp backend.hcl.example backend.hcl            # fill in from bootstrap output
cp terraform.tfvars.example terraform.tfvars  # subscription, email, admin object IDs
terraform init -backend-config=backend.hcl
terraform plan -out tfplan
terraform apply tfplan                        # ~15-20 min (AKS + PostgreSQL)
terraform output
```

## 4. Connect and install the ingress controller

```bash
az aks get-credentials -g $(terraform output -raw resource_group) -n $(terraform output -raw aks_name)
kubelogin convert-kubeconfig -l azurecli
../../../scripts/install-cluster-addons.sh   # prints the public IP
```

## 5. Deploy the app

Push to `main` (the `deploy` workflow builds the image, pushes to ACR and runs `helm upgrade --atomic`), or the first time by hand:

```bash
helm upgrade --install payments-api helm/payments-api -n payments --create-namespace \
  -f helm/payments-api/values-dev.yaml \
  --set image.repository=$(terraform -chdir=infra/environments/dev output -raw acr_login_server)/payments-api \
  --set image.tag=<tag you pushed> \
  --set workloadIdentity.clientId=$(terraform -chdir=infra/environments/dev output -raw workload_identity_client_id) \
  --set workloadIdentity.tenantId=$(terraform -chdir=infra/environments/dev output -raw tenant_id) \
  --set keyVault.name=$(terraform -chdir=infra/environments/dev output -raw key_vault_name) \
  --atomic --wait
./scripts/smoke-test.sh http://<ingress-ip>
```

## 6. Exercise it (this is the learning)

- Break a deploy on purpose (bad image tag) and watch `--atomic` roll back.
- Follow `docs/runbooks/crashloop.md` after setting a bad `DATABASE_URL`.
- Scale down the DB subnet NSG rule and watch `/ready` fail and pods drop out of the Service.

## 7. Tear down (avoid surprise bills)

```bash
cd infra/environments/dev && terraform destroy
az group delete -n rg-paylab-tfstate   # only when you are completely finished
```

## Known limits to be aware of

- The DB password is in Terraform state. State is in an Entra-only storage account with versioning; do not widen access.
- Key Vault and ACR keep public endpoints (RBAC-protected). Private endpoints are the prod hardening step.
- Prod deploy job in `deploy.yml` is a stub gated by `ENABLE_PROD`; fill it in once you apply the prod environment.
