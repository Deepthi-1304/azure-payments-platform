resource "random_password" "admin" {
  length  = 32
  special = false # keeps the connection URL free of characters that need escaping
}

resource "azurerm_postgresql_flexible_server" "this" {
  name                = "psql-${var.name}"
  location            = var.location
  resource_group_name = var.resource_group_name
  version             = "16"
  sku_name            = var.sku_name
  storage_mb          = var.storage_mb
  tags                = var.tags

  # Private only: injected into the delegated subnet, resolved via private DNS.
  delegated_subnet_id           = var.delegated_subnet_id
  private_dns_zone_id           = var.private_dns_zone_id
  public_network_access_enabled = false

  administrator_login    = "paymentsadmin"
  administrator_password = random_password.admin.result

  backup_retention_days        = var.backup_retention_days
  geo_redundant_backup_enabled = false

  lifecycle {
    ignore_changes = [zone] # Azure assigns the zone; avoids a perpetual diff
  }
}

resource "azurerm_postgresql_flexible_server_database" "payments" {
  name      = "payments"
  server_id = azurerm_postgresql_flexible_server.this.id
  charset   = "UTF8"
  collation = "en_US.utf8"
}
