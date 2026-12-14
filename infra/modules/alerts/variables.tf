variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "log_analytics_workspace_id" { type = string }
variable "aks_id" { type = string }
variable "database_id" { type = string }
variable "action_group_id" { type = string }
variable "tags" { type = map(string) }
