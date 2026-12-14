# The identity the payments pods use to read Key Vault. No client secret exists:
# AKS issues a token for the pod's service account and Entra ID exchanges it.
resource "azurerm_user_assigned_identity" "workload" {
  name                = "id-${var.name}-payments"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags
}

resource "azurerm_federated_identity_credential" "workload" {
  name      = "aks-${var.namespace}-${var.service_account}"
  parent_id = azurerm_user_assigned_identity.workload.id
  audience  = ["api://AzureADTokenExchange"]
  issuer    = var.oidc_issuer_url
  subject   = "system:serviceaccount:${var.namespace}:${var.service_account}"
}

resource "azurerm_role_assignment" "kv_reader" {
  scope                = var.key_vault_id
  role_definition_name = "Key Vault Secrets User"
  principal_id         = azurerm_user_assigned_identity.workload.principal_id
}
