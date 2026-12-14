#!/usr/bin/env bash
# One-time setup, run by you with `az login` done and the right subscription selected:
#   1. Terraform remote-state storage account (Entra ID auth, no keys)
#   2. An Entra app + federated credentials so GitHub Actions can log in with OIDC
# Usage: ./scripts/bootstrap.sh <github-owner>/<repo>
set -euo pipefail

REPO="${1:?usage: bootstrap.sh <github-owner>/<repo>}"
LOCATION="${LOCATION:-canadacentral}"
RG="rg-paylab-tfstate"
SA="stpaylabtfstate$(openssl rand -hex 3)"
SUB_ID="$(az account show --query id -o tsv)"
TENANT_ID="$(az account show --query tenantId -o tsv)"
ME="$(az ad signed-in-user show --query id -o tsv)"

az group create -n "$RG" -l "$LOCATION" -o none
az storage account create -n "$SA" -g "$RG" -l "$LOCATION" --sku Standard_LRS \
  --min-tls-version TLS1_2 --allow-blob-public-access false --allow-shared-key-access false \
  --https-only true -o none
az storage account blob-service-properties update --account-name "$SA" -g "$RG" \
  --enable-versioning true --enable-delete-retention true --delete-retention-days 14 -o none
SA_ID="$(az storage account show -n "$SA" -g "$RG" --query id -o tsv)"
az role assignment create --assignee "$ME" --role "Storage Blob Data Contributor" --scope "$SA_ID" -o none
az storage container create --account-name "$SA" -n tfstate --auth-mode login -o none

APP_ID="$(az ad app create --display-name "github-${REPO//\//-}" --query appId -o tsv)"
az ad sp create --id "$APP_ID" -o none
SP_OBJ="$(az ad sp show --id "$APP_ID" --query id -o tsv)"

# Which GitHub runs may use this identity: PRs, main, and the named environments.
add_cred() { # name subject
  az ad app federated-credential create --id "$APP_ID" --parameters "{
    \"name\": \"$1\", \"issuer\": \"https://token.actions.githubusercontent.com\",
    \"subject\": \"$2\", \"audiences\": [\"api://AzureADTokenExchange\"]}" -o none
}
add_cred pull-request "repo:${REPO}:pull_request"
add_cred main-branch "repo:${REPO}:ref:refs/heads/main"
for e in dev prod dev-plan prod-plan; do add_cred "env-$e" "repo:${REPO}:environment:$e"; done

# Terraform creates role assignments, so the identity needs Contributor + User Access Administrator.
az role assignment create --assignee-object-id "$SP_OBJ" --assignee-principal-type ServicePrincipal \
  --role Contributor --scope "/subscriptions/$SUB_ID" -o none
az role assignment create --assignee-object-id "$SP_OBJ" --assignee-principal-type ServicePrincipal \
  --role "User Access Administrator" --scope "/subscriptions/$SUB_ID" -o none
az role assignment create --assignee-object-id "$SP_OBJ" --assignee-principal-type ServicePrincipal \
  --role "Storage Blob Data Contributor" --scope "$SA_ID" -o none

cat <<OUT

Done. Add these as GitHub repo *variables* (Settings > Secrets and variables > Actions > Variables).
They are identifiers, not secrets; there is no client secret anywhere.

  AZURE_CLIENT_ID        = $APP_ID
  AZURE_TENANT_ID        = $TENANT_ID
  AZURE_SUBSCRIPTION_ID  = $SUB_ID
  TFSTATE_RG             = $RG
  TFSTATE_STORAGE        = $SA
  ALERT_EMAIL            = <your email>

Local backend config for infra/environments/dev/backend.hcl:
  resource_group_name  = "$RG"
  storage_account_name = "$SA"
  container_name       = "tfstate"

Object IDs for cluster_admin_principal_ids in terraform.tfvars:
  you:            $ME
  GitHub deploy:  $SP_OBJ
OUT
