targetScope = 'subscription'

// =================================================================================================
// Main parameters
// =================================================================================================

@description('Foundry project name supplied by the microsoft.foundry provider. Kept for provider parameter compatibility.')
param foundryProjectName string

@minLength(1)
@maxLength(64)
@description('Name of the application. Used to ensure resource names are unique.')
param environmentName string = foundryProjectName

@minLength(1)
@description('Primary location for all resources')
param location string

@description('Principal ID supplied by the microsoft.foundry provider. Kept for provider parameter compatibility.')
param principalId string = ''

@description('Resource group name supplied by the microsoft.foundry provider. Kept for provider parameter compatibility.')
param resourceGroupName string

@description('Resource token salt supplied by the microsoft.foundry provider. Kept for provider parameter compatibility.')
param resourceTokenSalt string = ''

// =================================================================================================
// Project module parameters
// =================================================================================================

@description('Name of the Cognitive Services account')
param accountName string = '${environmentName}acct'

@description('Name of the Cognitive Services project')
param projectName string = '${environmentName}proj'

@description('Name of the Container Registry')
param containerRegistryName string = '${environmentName}acr'

@description('SKU of Cognitive Services account')
param cognitiveServicesSku string = 'S0'

@description('SKU of Container Registry')
@allowed(['Basic', 'Standard', 'Premium'])
param containerRegistrySku string = 'Basic'

param agentName string = '${environmentName}-autopilot-agent'

// =================================================================================================
// Model deployment parameters
// =================================================================================================

// @description('Model name')
// param modelName string = 'gpt-5-mini'

// @description('Model version')
// param modelVersion string = '2025-08-07'

// =================================================================================================
// Common parameters
// =================================================================================================

@description('Tags to apply to all resources')
param tags object = {}

// =================================================================================================
// Resource group
// =================================================================================================

resource targetResourceGroup 'Microsoft.Resources/resourceGroups@2024-03-01' = {
  name: resourceGroupName
  location: location
  tags: tags
}

// =================================================================================================
// Module deployments
// =================================================================================================

// 1. Deploy the project module (Cognitive Services account, project, and Container Registry)
module project 'modules/project.bicep' = {
  name: 'project-deployment'
  scope: targetResourceGroup
  params: {
    accountName: accountName
    projectName: projectName
    containerRegistryName: containerRegistryName
    location: location
    tags: tags
    cognitiveServicesSku: cognitiveServicesSku
    containerRegistrySku: containerRegistrySku
    // modelName: modelName
    // modelVersion: modelVersion
  }
}

// =================================================================================================
// Outputs - These become environment variables in post-provision.sh
// =================================================================================================

@description('ACR login server endpoint')
output AZURE_CONTAINER_REGISTRY_ENDPOINT string = project.outputs.acrloginServer

output FOUNDRY_PROJECT_ENDPOINT string = project.outputs.foundryProjectEndpoint

output AZURE_AI_PROJECT_ID string = project.outputs.foundryProjectResourceId

output AZURE_AI_ACCOUNT_NAME string = accountName

output AZURE_AI_PROJECT_NAME string = projectName

// These sample-specific names have no microsoft.foundry canonical output key.
// Lower camel case avoids ARM SDK mangling of all-caps output names.
output agentName string = agentName

// output modelName string = modelName
