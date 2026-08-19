param(
    [Parameter(Mandatory = $true)]
    [string]$ServiceName
)

$ErrorActionPreference = "Stop"

function Get-AzdEnvironmentValue {
    param([Parameter(Mandatory = $true)][string]$Key)

    $output = & azd env get-value $Key --no-prompt
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to read azd environment value '$Key'."
    }
    $value = ($output | Out-String).Trim()
    if ([string]::IsNullOrWhiteSpace($value)) {
        throw "azd environment value '$Key' is required after deployment."
    }
    return $value
}

$serviceKey = $ServiceName.ToUpper().Replace("-", "_").Replace(" ", "_")
$principalId = Get-AzdEnvironmentValue "AGENT_${serviceKey}_INSTANCE_IDENTITY_PRINCIPAL_ID"
$projectResourceId = Get-AzdEnvironmentValue "AZURE_AI_PROJECT_ID"
$projectSegments = $projectResourceId -split "/projects/", 2
if ($projectSegments.Count -ne 2 -or [string]::IsNullOrWhiteSpace($projectSegments[0])) {
    throw "AZURE_AI_PROJECT_ID is not a Foundry project resource ID: '$projectResourceId'."
}
$accountScope = $projectSegments[0]

$roleDefinitionId = "a97b65f3-24c7-4388-baec-2e87135dc908" # Cognitive Services User

Write-Host "Granting Cognitive Services User to the hosted agent identity on $accountScope..."
$assignmentOutput = az role assignment create `
    --assignee-object-id $principalId `
    --assignee-principal-type ServicePrincipal `
    --role $roleDefinitionId `
    --scope $accountScope `
    --only-show-errors 2>&1 | Out-String

if ($LASTEXITCODE -ne 0 -and $assignmentOutput -notmatch "RoleAssignmentExists") {
    throw "Failed to grant Cognitive Services User to the hosted agent identity: $assignmentOutput"
}

if ($assignmentOutput -match "RoleAssignmentExists") {
    Write-Host "Cognitive Services User role assignment already exists."
} else {
    Write-Host "Cognitive Services User role assignment created."
}