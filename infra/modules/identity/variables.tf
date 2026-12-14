variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "oidc_issuer_url" { type = string }
variable "key_vault_id" { type = string }
variable "namespace" {
  type    = string
  default = "payments"
}
variable "service_account" {
  type    = string
  default = "payments-api"
}
variable "tags" { type = map(string) }
