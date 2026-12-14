output "resource_group" { value = azurerm_resource_group.this.name }
output "aks_name" { value = module.aks.name }
output "acr_login_server" { value = module.acr.login_server }
output "acr_name" { value = module.acr.name }
output "key_vault_name" { value = module.keyvault.name }
output "workload_identity_client_id" { value = module.identity.client_id }
output "tenant_id" { value = data.azurerm_client_config.current.tenant_id }
