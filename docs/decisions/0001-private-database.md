# 0001: Private-only PostgreSQL
**Decision:** PostgreSQL Flexible Server is VNet-injected into a delegated subnet with a private DNS zone; public access disabled; NSG allows 5432 only from the AKS subnet.
**Why:** a payments database should not have an internet-facing endpoint; network isolation is a baseline control for card/financial data.
**Trade-off:** you cannot connect from your laptop. Use a debug pod in the cluster, or add a bastion/VPN later.
