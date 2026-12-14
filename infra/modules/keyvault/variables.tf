variable "name" {
  type        = string
  description = "Globally unique, 3-24 chars."
}
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "purge_protection_enabled" {
  type    = bool
  default = false
}
variable "public_network_access_enabled" {
  type    = bool
  default = true
}
variable "tags" { type = map(string) }
