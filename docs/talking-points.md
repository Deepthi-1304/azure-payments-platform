# Talking about this project honestly

Say: "This is a personal lab I built to practise patterns I use at work: IaC, AKS, secrets, pipelines, alerting. I built it on my own subscription with fictional data."

Do not say it was a production system, or present it as work experience.

Be ready to explain, in your own words, from the code:
- Why the unique constraint (not an `if` check) is what makes idempotency safe under concurrency.
- Why readiness checks the DB but liveness does not (a DB outage should remove pods from traffic, not restart them in a loop).
- What workload identity is and the flow: pod token, OIDC issuer, federated credential, Key Vault role.
- What `--atomic` does, and what `maxUnavailable: 0` does during a rollout.
- Why remote state, a separate state per environment, and what is sensitive in state.
- One thing that broke while you deployed it and how you fixed it (you will have one; use the real one).
- What you would do next: private endpoints, cert-manager TLS, Azure Policy, Entra auth for Postgres, blue/green, DR.
