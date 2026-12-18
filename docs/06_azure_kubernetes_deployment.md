# Azure + Kubernetes: hosting, CI/CD and production deployment (Day 7)

## 1. What runs where (the honest picture)
| Component | Where it runs on Azure | Why |
|---|---|---|
| Endur application / grid servers | Azure VMs (Windows/Linux per version) or vendor-managed hosting | Vendor-supported topology; not a Kubernetes workload |
| ETRM database | **Azure SQL Managed Instance** (or Oracle on VMs / Oracle Database@Azure for Oracle shops) | Near-full SQL Server compatibility: SQL Agent, cross-DB queries, CLR where needed |
| Custom services around the ETRM (report APIs, integration adapters, event consumers) | **AKS** | Small, stateless, release often: the right shape for containers |
| Container images | **Azure Container Registry** | Private, scanned, tagged by git SHA |
| Secrets & certificates | **Key Vault**, mounted into pods by the CSI driver | No passwords in Git, config or pipelines |
| Identity | **Entra ID**: SSO for people, **workload identity** for pods, **OIDC federation** for GitHub Actions | No long-lived credentials anywhere |
| Logs / metrics / alerts | **Azure Monitor + Log Analytics** (Container Insights) | One place for Ops to look |
| Network | Hub-spoke VNets, Private Endpoints, internal ingress | Nothing trading-related on the public internet |

## 2. Repo map
```
services/cr1042-report-api/   FastAPI service + report_job.py (CronJob) + Dockerfile + tests
deploy/k8s/base/              Deployment, Service, HPA, CronJob, ConfigMap, SecretProviderClass, PVC, ServiceAccount
deploy/k8s/overlays/{dev,uat,prod}   namespace, replicas, SQL host, image tag (set by the pipeline)
deploy/azure/main.bicep       Log Analytics, ACR, Key Vault, AKS (OIDC + workload identity + KV CSI), pod identity, RBAC
.github/workflows/cd.yml      test → build image in ACR → dev → uat (approval) → prod (approval)
.github/workflows/deploy-aks.yml   reusable deploy: kustomize, rollout status, auto rollback, smoke test
```

## 3. One-time setup (per environment)
```bash
# 1 · infrastructure
az group create -n rg-etrm-prod -l centralindia
az deployment group create -g rg-etrm-prod -f deploy/azure/main.bicep -p prefix=etrmlab env=prod
#    note the outputs: aksName, acrLoginServer, keyVaultName, workloadIdentityClientId, tenantId

# 2 · the database secret (created by the DBA, never by the pipeline)
az keyvault secret set --vault-name <keyVaultName> -n sql-password --value '<from the DBA>'

# 3 · put the outputs into deploy/k8s/base/serviceaccount.yaml and secretproviderclass.yaml
#     (client ID, tenant ID, vault name), and the SQL MI host names into the overlays

# 4 · GitHub → Azure trust without secrets: an Entra app with federated credentials for
#     repo:<org>/etrm-code-lab:environment:dev | uat | production, with AcrPush on ACR and
#     "Azure Kubernetes Service Cluster User" + namespace RBAC on AKS.
# 5 · GitHub repository variables: AZURE_CLIENT_ID, AZURE_TENANT_ID, AZURE_SUBSCRIPTION_ID,
#     ACR_NAME, ACR_LOGIN_SERVER, AKS_RESOURCE_GROUP, AKS_CLUSTER_NAME
# 6 · GitHub environments: dev (no gate), uat (Middle Office reviewer), production (CAB approver + wait timer)
```

## 4. A release, end to end
1. PR merged to `main` → `test` job runs the service's unit tests (and `ci.yml` runs Maven + SQL labs).
2. `image` job: `az acr build` → `cr1042-report:<sha7>`. **One image** for all environments.
3. `dev` deploys automatically: kustomize pins the tag, `kubectl apply -k`, `rollout status`, smoke test `/readyz`.
4. `uat` waits for the reviewer. Same image, UAT overlay.
5. `prod` waits for the CAB approver, inside the change window. On a failed rollout the job runs `kubectl rollout undo` and fails loudly.

## 5. Deployment strategies (and when to use which)
| Strategy | How on AKS | Use for |
|---|---|---|
| Rolling update | default `RollingUpdate`, `maxUnavailable: 0` + honest readiness probe | most service releases |
| Blue-green | two Deployments (`-blue`, `-green`), switch the Service selector | risky schema-coupled changes; instant switch-back |
| Canary | ingress/service-mesh traffic split (e.g. 10% → 100%) | user-facing APIs with real traffic |
| Rollback | `kubectl rollout undo` or redeploy previous SHA tag | always rehearsed in UAT |

**Endur itself** does not move this way: its code and configuration go through the vendor migration package (e.g. CMM),
the jar import and the Saturday window from `requirement/CR-1042_05_release_runbook.md`. The pipeline above is for the services around it.

## 6. Production checklist (architect's view)
- [ ] Private endpoints for SQL MI, Key Vault, ACR; AKS API server private or IP-restricted
- [ ] Workload identity only; no Kubernetes Secrets holding passwords; Key Vault purge protection on
- [ ] Requests/limits, probes, PodDisruptionBudget for multi-replica services, zones 1-2-3
- [ ] Alerts: CronJob failed, pod restarts, 5xx rate, p95 latency, Key Vault access denied
- [ ] DR: SQL MI failover group (RPO/RTO agreed with the business), AKS rebuilt from Bicep + Git (stateless)
- [ ] Cost: autoscaler min counts per env, dev cluster stopped out of hours
- [ ] Change management: GitHub environments = approval evidence for audit/SOX
