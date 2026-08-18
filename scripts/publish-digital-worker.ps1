$ErrorActionPreference = "Stop"

Write-Host "Starting Digital Worker publish script..."

function Import-AzdEnvironment {
    param([string]$ProjectRoot)

    $configPath = Join-Path $ProjectRoot ".azure/config.json"
    if (-not (Test-Path $configPath)) {
        throw "Cannot find '$configPath'. Run this script from an azd project after 'azd deploy'."
    }

    $environmentName = (Get-Content $configPath -Raw | ConvertFrom-Json).defaultEnvironment
    if ([string]::IsNullOrWhiteSpace($environmentName)) {
        throw "No default azd environment is configured in '$configPath'."
    }

    $environmentPath = Join-Path $ProjectRoot ".azure/$environmentName/.env"
    if (-not (Test-Path $environmentPath)) {
        throw "Cannot find '$environmentPath'. Run 'azd deploy' for environment '$environmentName' first."
    }

    foreach ($line in Get-Content $environmentPath) {
        if ($line -notmatch '^(?<key>[A-Za-z_][A-Za-z0-9_]*)=(?<value>.*)$') {
            continue
        }

        $key = $Matches.key
        if (-not [string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($key))) {
            continue
        }

        $value = $Matches.value
        if ($value.Length -ge 2 -and $value.StartsWith('"') -and $value.EndsWith('"')) {
            $value = $value.Substring(1, $value.Length - 2).Replace('\"', '"')
        }

        [Environment]::SetEnvironmentVariable($key, $value, 'Process')
    }
}

$projectRoot = Split-Path -Parent $PSScriptRoot
Import-AzdEnvironment -ProjectRoot $projectRoot

$AzureAIProjectEndpoint = $env:AGENT_FOUNDRY_AUTOPILOT_DW_PROJECT_ENDPOINT
$AgentName = $env:AGENT_FOUNDRY_AUTOPILOT_DW_NAME
$BlueprintClientId = $env:AGENT_FOUNDRY_AUTOPILOT_DW_BLUEPRINT_CLIENT_ID

foreach ($requiredVariable in @(
    "AGENT_FOUNDRY_AUTOPILOT_DW_PROJECT_ENDPOINT",
    "AGENT_FOUNDRY_AUTOPILOT_DW_NAME",
    "AGENT_FOUNDRY_AUTOPILOT_DW_BLUEPRINT_CLIENT_ID"
)) {
    if ([string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($requiredVariable))) {
        throw "Required environment variable '$requiredVariable' is not set. Run 'azd deploy' for this agent first."
    }
}

Write-Host "Resources were deployed to: location $env:AZURE_LOCATION subscriptionId $env:AZURE_SUBSCRIPTION_ID agentName $AgentName"

$agentPublishUrl = "$($AzureAIProjectEndpoint)/agents/$($AgentName)/microsoft365/publish?api-version=2025-11-15-preview"

# Construct JSON body based on Microsoft365PublishRequest
$body = @{
    agentDisplayName            = $AgentName
    publishAsAutopilot          = $true
    publishScope                = "Tenant"
    appVersion                  = "1.0.0"
    canRespondWithoutMention    = $true
    shortDescription            = "Foundry A365 Agent deployed via Azure Developer CLI"
    fullDescription             = "A Foundry A365 agent example that demonstrates integration with Microsoft 365 and Azure Cognitive Services."
    developerName               = "Azure Developer"
    developerWebsiteUrl         = "https://azure.microsoft.com"
    privacyUrl                  = "https://privacy.microsoft.com"
    termsOfUseUrl               = "https://www.microsoft.com/legal/terms-of-use"
    useAgenticUserTemplate      = $true
    agenticUserTemplate         = @{
            Id                         = "digitalWorkerTemplate"
            File                       = "agenticUserTemplateManifest.json"
            SchemaVersion              = "0.1.0-preview"
            AgentIdentityBlueprintId   = $BlueprintClientId
            CommunicationProtocol      = "activityProtocol"
    }
}

$jsonBody = $body | ConvertTo-Json -Depth 10

$aiAzureToken = az account get-access-token --resource https://ai.azure.com --query accessToken -o tsv


Write-Host "Sending Microsoft 365 publish request to $agentPublishUrl..."
Write-Host "JSON Body:"
Write-Host $jsonBody

# Send POST request

try{
    $response = Invoke-RestMethod -Uri $agentPublishUrl `
    -Method Post `
    -Headers @{
        "Content-Type" = "application/json"
        "Accept"       = "application/json"
        "Authorization" = "Bearer $($aiAzureToken)"
    } `
    -Body $jsonBody

    Write-Host ""
    Write-Host "Response:"
    $response | ConvertTo-Json -Depth 5 | Write-Host
}
catch {
    $errorBody = $_.ErrorDetails.Message
    $err = $errorBody | ConvertFrom-Json
    if ($err.error.code -eq "UserError" -and
        $err.error.message -like "*version already exists*") {

        Write-Host "A digital worker is already published with this version. Ignoring."
    }
    else {
        $requestId = $err.error.additionalInfo.request_id
        if (-not [string]::IsNullOrWhiteSpace($requestId)) {
            throw "Digital Worker publish failed with request ID ${requestId}: $($err.error.code) - $($err.error.message)"
        }
        throw
    }
}

Write-Host ""
Write-Host "Publish digital worker script finished."
