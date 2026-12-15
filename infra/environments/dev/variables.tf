variable "subscription_id" { type = string }
variable "location" {
  type    = string
  default = "canadacentral"
}
variable "environment" {
  type    = string
  default = "dev"
}
variable "alert_email" { type = string }

variable "vnet_cidr" {
  type    = string
  default = "10.10.0.0/16"
}
variable "aks_subnet_cidr" {
  type    = string
  default = "10.10.0.0/22"
}
variable "db_subnet_cidr" {
  type    = string
  default = "10.10.4.0/24"
}

variable "aks_node_vm_size" {
  type    = string
  default = "Standard_D2s_v7"
}
variable "aks_min_nodes" {
  type    = number
  default = 1
}
variable "aks_max_nodes" {
  type    = number
  default = 2
}
variable "aks_sku_tier" {
  type    = string
  default = "Free"
}
variable "acr_sku" {
  type    = string
  default = "Basic"
}
variable "db_sku_name" {
  type    = string
  default = "B_Standard_B1ms"
}
variable "db_backup_retention_days" {
  type    = number
  default = 7
}
variable "kv_purge_protection" {
  type    = bool
  default = false
}

variable "cluster_admin_principal_ids" {
  type        = list(string)
  default     = []
  description = "Object IDs of you and the GitHub deploy identity (see docs/deployment-guide.md)."
}

variable "monthly_budget" {
  type        = number
  default     = 75
  description = "Budget (in your billing currency) for the environment resource group; alerts at 50/80/100%."
}
variable "budget_start_date" {
  type        = string
  default     = "2026-12-01T00:00:00Z"
  description = "Must be the first day of a month."
}
