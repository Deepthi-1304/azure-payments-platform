# Runbook: payments pods in CrashLoopBackOff

**Alert:** `alert-*-crashloop` (severity 1). **Impact:** reduced or no capacity for `/payments`.

## 1. Confirm
```bash
kubectl -n payments get pods
kubectl -n payments describe pod <pod>      # Events: OOMKilled? probe failures? image pull?
kubectl -n payments logs <pod> --previous   # logs from the crashed container
```

## 2. Common causes
| Symptom | Likely cause | Fix |
|---|---|---|
| `OOMKilled`, exit 137 | memory limit too low | raise `resources.limits.memory`, redeploy |
| Log: connection refused / timeout to DB | NSG/DNS change, DB stopped | check DB state; check `snet-db` NSG allows AKS subnet; `nslookup` the FQDN from a debug pod |
| Log: `password authentication failed` | secret out of sync with DB | compare Key Vault `database-url` with Terraform output; rotate and restart |
| `CreateContainerConfigError`, secret not found | CSI mount failed | `describe pod` for `FailedMount`; check federated credential subject and *Key Vault Secrets User* role |
| `ImagePullBackOff` | tag missing or AcrPull missing | confirm the tag exists in ACR; check kubelet role assignment |
| Started right after a deploy | bad release | `helm history payments-api -n payments` then `helm rollback payments-api <rev> -n payments` |

## 3. Verify recovery
`kubectl -n payments rollout status deploy/payments-api`, then `scripts/smoke-test.sh`. The alert auto-resolves once no pod is crash-looping.

## 4. After
Write down root cause and what would have caught it earlier.
