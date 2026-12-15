# Troubleshooting log

Things that broke while I was building and deploying this on my own Azure subscription, and what I did about them.

## Terraform validate: missing tenant_id

I turned on Entra ID and Azure RBAC for the AKS cluster, and `terraform validate` complained that `tenant_id` was missing. I added a `data "azurerm_client_config"` block and used it to fill the value in. After that, validate passed for both dev and prod.

## Container crashed right after starting

The Docker container exited straight away. The app was trying to create its SQLite file in a folder the non-root user can't write to. I now pass `DATABASE_URL` in explicitly and removed the default from the code, so a missing setting fails clearly instead of quietly using a wrong database.

## bootstrap.sh failed in Git Bash (MissingSubscription)

I was logged in, but the Azure CLI said the subscription was missing. Git Bash had changed `/subscriptions/...` into a Windows-style path. Running `export MSYS_NO_PATHCONV=1` fixed it. I deleted the half-created resource group and ran the script again.

## terraform init in PowerShell

`terraform init -backend-config=backend.hcl` failed with "No positional arguments". PowerShell was splitting the argument at the `=`. Putting it in quotes fixed it.

## VM size not allowed

My plan used `Standard_B2s`, but my free-trial subscription couldn't use it in canadacentral. I checked which sizes and how much quota I had, and went with `Standard_D2s_v7`. I stayed away from the Arm sizes because my image is built for x86.

## Terraform wanted to remove a service endpoint

The plan showed one change I hadn't made: removing a `Microsoft.Storage` endpoint from the database subnet. Azure adds that endpoint itself when you put PostgreSQL in a subnet. I added it to my Terraform so the code matches what's really there.

## Alert failed to create

Apply stopped on the node CPU alert, saying it couldn't find the `cpuUsagePercentage` metric. The cluster was brand new and hadn't reported that metric yet. I set `skip_metric_validation = true` on that alert and applied again. It finished with 31 resources.

## Helm: "cannot unmarshal object into labels of type string"

My `ingress.yaml` had the annotations indented inside the labels section. I moved them up to sit next to labels and checked the result with `helm template` before deploying again.

## Breaking it on purpose: bad image tag

I deployed a tag that didn't exist to see what would happen. The new pod went to `ErrImagePull` and then `ImagePullBackOff`, but the old pod kept serving requests, because the rolling update won't remove it until the new one is ready. `kubectl describe pod` and the Events section showed the real cause. There was also a 401 message in there that looked important but wasn't. `helm rollback payments-api 1` put things back.

My crash-loop alert didn't cover `ImagePullBackOff`, so I widened it. I haven't seen that alert fire yet.

## Log Analytics queries returned nothing

I was querying `ContainerLogV2`, which was empty on my cluster. The data was in `ContainerLog`. I should have checked which tables had data first.

## Red "Deployments" box on GitHub

The deploy workflow ran on every push to main, but I hadn't set the repository variables it needs, so the Azure login failed. I switched it to manual-only until I set it up properly.