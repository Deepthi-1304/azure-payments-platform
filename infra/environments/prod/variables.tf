variable "subscription_id" { type = string }
variable "location" {
  type    = string
  default = "canadacentral"
}
variable "environment" {
  type    = string
  default = "prod"
}
variable "alert_email" { type = string }

variable "vnet_cidr" {
  type    = string
  default = "10.20.0.0/16"
}
variable "aks_subnet_cidr" {
  type    = string
  default = "10.20.0.0/22"
}
variable "db_subnet_cidr" {
  type    = string
  default = "10.20.4.0/24"
}

variable "aks_node_vm_size" {
  type    = string
  default = "Standard_D2s_v5"
}
variable "aks_min_nodes" {
  type    = number
  default = 2
}
variable "aks_max_nodes" {
  type    = number
  default = 4
}
variable "aks_sku_tier" {
  type    = string
  default = "Standard"
}
variable "acr_sku" {
  type    = string
  default = "Standard"
}
variable "db_sku_name" {
  type    = string
  default = "GP_Standard_D2s_v3"
}
variable "db_backup_retention_days" {
  type    = number
  default = 14
}
variable "kv_purge_protection" {
  type    = bool
  default = true
}

variable "cluster_admin_principal_ids" {
  type        = list(string)
  default     = []
  description = "Object IDs of you and the GitHub deploy identity (see docs/deployment-guide.md)."
}

variable "monthly_budget" {
  type        = number
  default     = 300
  description = "Budget (in your billing currency) for the environment resource group; alerts at 50/80/100%."
}
variable "budget_start_date" {
  type        = string
  default     = "2026-12-01T00:00:00Z"
  description = "Must be the first day of a month."
}
