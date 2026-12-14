# 0002: Workload identity instead of stored credentials
**Decision:** pods authenticate to Key Vault with a federated user-assigned identity; GitHub authenticates to Azure with OIDC. No client secrets or service-principal passwords exist.
**Why:** nothing to leak, rotate or expire; access is scoped to one service account in one namespace.
**Trade-off:** more moving parts to debug (issuer URL, subject string, role assignment, propagation delay).
