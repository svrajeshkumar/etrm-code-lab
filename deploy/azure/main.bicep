// =====================================================================
// ETRM CODE LAB | Day 7 | Azure landing zone for the services AROUND the ETRM
//   Log Analytics, ACR, Key Vault, AKS (OIDC + workload identity + Key Vault CSI + Container Insights),
//   a user-assigned identity for the cr1042-report pods with a federated credential, and RBAC.
// NOT in here (on purpose):
//   - Endur app servers: Azure VMs or vendor-hosted, built by the ETRM platform team / vendor
//   - Azure SQL Managed Instance: owned by the DB team (VNet-injected); pass its host name to the app config
// Deploy:  az deployment group create -g rg-etrm-lab -f deploy/azure/main.bicep -p prefix=etrmlab env=prod
// =====================================================================
@description('Short name prefix, lowercase letters/digits')
param prefix string = 'etrmlab'
@allowed(['dev', 'uat', 'prod'])
param env string = 'dev'
param location string = resourceGroup().location
@description('Kubernetes namespace the report service runs in (must match the kustomize overlay)')
param k8sNamespace string = 'etrm-${env}'
param nodeVmSize string = 'Standard_D4ds_v5'

var name = '${prefix}-${env}'
var acrPullRole = '7f951dda-4ed3-4680-a7ca-43fe172d538d'          // AcrPull
var kvSecretsUserRole = '4633458b-17de-408a-b874-0445c86b69e6'    // Key Vault Secrets User

resource logs 'Microsoft.OperationalInsights/workspaces@2023-09-01' = {
  name: '${name}-logs'
  location: location
  properties: { sku: { name: 'PerGB2018' }, retentionInDays: 30 }
}

resource acr 'Microsoft.ContainerRegistry/registries@2023-07-01' = {
  name: replace('${prefix}${env}acr', '-', '')
  location: location
  sku: { name: 'Standard' }
  properties: { adminUserEnabled: false }
}

resource kv 'Microsoft.KeyVault/vaults@2023-07-01' = {
  name: '${name}-kv'
  location: location
  properties: {
    tenantId: subscription().tenantId
    sku: { family: 'A', name: 'standard' }
    enableRbacAuthorization: true
    enableSoftDelete: true
    enablePurgeProtection: true
    // Production: set publicNetworkAccess to 'Disabled' and add a private endpoint in the AKS VNet
    publicNetworkAccess: env == 'prod' ? 'Disabled' : 'Enabled'
  }
}

resource aks 'Microsoft.ContainerService/managedClusters@2024-02-01' = {
  name: '${name}-aks'
  location: location
  identity: { type: 'SystemAssigned' }
  properties: {
    dnsPrefix: name
    enableRBAC: true
    agentPoolProfiles: [
      {
        name: 'system'
        mode: 'System'
        vmSize: nodeVmSize
        osType: 'Linux'
        count: 2
        enableAutoScaling: true
        minCount: 2
        maxCount: 5
        availabilityZones: ['1', '2', '3']
      }
    ]
    networkProfile: { networkPlugin: 'azure', networkPolicy: 'azure' }
    oidcIssuerProfile: { enabled: true }
    securityProfile: { workloadIdentity: { enabled: true } }
    addonProfiles: {
      azureKeyvaultSecretsProvider: { enabled: true, config: { enableSecretRotation: 'true' } }
      omsagent: { enabled: true, config: { logAnalyticsWorkspaceResourceID: logs.id } }
    }
  }
}

// Pods log in to Key Vault as this identity: no passwords in the cluster
resource podIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2023-01-31' = {
  name: '${name}-cr1042-id'
  location: location
}

resource fedCred 'Microsoft.ManagedIdentity/userAssignedIdentities/federatedIdentityCredentials@2023-01-31' = {
  parent: podIdentity
  name: 'aks-cr1042-report'
  properties: {
    issuer: aks.properties.oidcIssuerProfile.issuerURL
    subject: 'system:serviceaccount:${k8sNamespace}:cr1042-report'
    audiences: ['api://AzureADTokenExchange']
  }
}

resource acrPull 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(acr.id, aks.id, acrPullRole)
  scope: acr
  properties: {
    principalId: aks.properties.identityProfile.kubeletidentity.objectId
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', acrPullRole)
    principalType: 'ServicePrincipal'
  }
}

resource kvRead 'Microsoft.Authorization/roleAssignments@2022-04-01' = {
  name: guid(kv.id, podIdentity.id, kvSecretsUserRole)
  scope: kv
  properties: {
    principalId: podIdentity.properties.principalId
    roleDefinitionId: subscriptionResourceId('Microsoft.Authorization/roleDefinitions', kvSecretsUserRole)
    principalType: 'ServicePrincipal'
  }
}

output aksName string = aks.name
output acrLoginServer string = acr.properties.loginServer
output keyVaultName string = kv.name
output workloadIdentityClientId string = podIdentity.properties.clientId
output tenantId string = subscription().tenantId
