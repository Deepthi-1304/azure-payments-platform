resource "azurerm_container_registry" "this" {
  name                          = var.name
  location                      = var.location
  resource_group_name           = var.resource_group_name
  sku                           = var.sku
  admin_enabled                 = false # no shared admin password; access is by identity only
  public_network_access_enabled = true  # Premium + private endpoint is the prod hardening step
  tags                          = var.tags
}
