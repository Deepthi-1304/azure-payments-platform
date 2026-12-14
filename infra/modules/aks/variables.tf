variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "subnet_id" { type = string }
variable "acr_id" { type = string }
variable "log_analytics_workspace_id" { type = string }
variable "node_vm_size" {
  type    = string
  default = "Standard_B2s"
}
variable "min_nodes" {
  type    = number
  default = 1
}
variable "max_nodes" {
  type    = number
  default = 2
}
variable "sku_tier" {
  type    = string
  default = "Free"
}
variable "cluster_admin_principal_ids" {
  type        = list(string)
  default     = []
  description = "Object IDs (you, and the GitHub deploy identity) allowed to administer the cluster."
}
variable "tags" { type = map(string) }
