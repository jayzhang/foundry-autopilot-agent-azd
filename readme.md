# 🤖 Foundry Digital Worker Agent Example

> A minimal example of provisioning, deploying, and publishing a Foundry Digital Worker with Azure Developer CLI.

---

## 📋 Prerequisites

**Note:** You must be enrolled in the [Frontier preview program](https://adoption.microsoft.com/en-us/copilot/frontier-program/) to publish a Foundry agent to Microsoft Agent 365.

Ensure you have the following installed:

| Requirement | Description |
|-------------|-------------|
| [Azure Developer CLI 1.31.1+](https://learn.microsoft.com/azure/developer/azure-developer-cli/install-azd) | Infrastructure deployment tool and extension host |
| [Python 3.11+](https://www.python.org/downloads/) | Agent runtime (built and packaged inside the Docker image) |
| [Docker](https://www.docker.com/products/docker-desktop/) | Optional for local image work; this sample uses a remote container build |

### 🔐 Required Permissions

- **Owner** role on the Azure subscription
- **Foundry User** or **Cognitive Services User** role on the Foundry project

The `postdeploy` hook grants the deployed hosted-agent instance identity the
**Cognitive Services User** role on the Foundry account so the container can
call the Azure OpenAI Responses API. The deployer therefore needs permission to
create role assignments; **Owner** satisfies both requirements.

---

## Install the Digital Worker-enabled azd extension

This sample requires the `azure.ai.agents` changes from
[Azure/azure-dev#9610](https://github.com/Azure/azure-dev/pull/9610), or a later published extension version that contains those changes.

Until that change is released, use the cross-platform extension bundle distributed with this sample:

```text
artifacts/azure-ai-agents_1.0.0-beta.10.zip
```

The same bundle supports Windows, macOS, and Linux. It was built from PR commit
`0e8f902cc833561d2c1228f017e6f39d9aab41cc` and has this SHA-256 checksum:

```text
26EBE00F52ADA5FBC7502697332E08C2CA29F0FDA7A9D6566203386F6CF92DA8
```

Verify the checksum before installing it.

PowerShell:

```powershell
(Get-FileHash ".\artifacts\azure-ai-agents_1.0.0-beta.10.zip" -Algorithm SHA256).Hash
```

macOS or Linux:

```bash
shasum -a 256 ./artifacts/azure-ai-agents_1.0.0-beta.10.zip
```

The bundle references two public extension dependencies. Install those dependencies first, then install the bundled PR build:

```powershell
azd extension install azure.ai.inspector
azd extension install azure.ai.projects
azd extension install "./artifacts/azure-ai-agents_1.0.0-beta.10.zip" --force
```

`--force` is required because this test bundle and the currently published extension use the same `1.0.0-beta.10` version number. Verify that the bundled version is active:

```powershell
azd extension list
```

The installed `azure.ai.agents` row should show version `1.0.0-beta.10` with `SOURCE` set to `bundle`.

> If you received this sample as a Git clone instead of a shared folder or archive, the bundle may be missing because `artifacts/` is intentionally excluded from Git. Obtain the ZIP from the person who shared this test build before continuing.

After the feature is released, install or upgrade the published extension instead:

```powershell
azd extension install azure.ai.agents --force
```

## 🚀 Quick Start

### Step 1: Authenticate

Sign in to the Azure tenant that will own the Azure resources and Microsoft 365 publication, then authenticate Azure Developer CLI.

```powershell
# Login to Azure CLI
az login

# Login to Azure Developer CLI
azd auth login
```

### Step 2: Choose a unique agent name

Before the first deployment, each tester must update [azure.yaml](./azure.yaml) with a unique name. This prevents multiple testers from creating or publishing the same Foundry agent when they use the same Foundry project or Microsoft 365 tenant.

Change the three highlighted values, using your own short identifier. For example, Jian can use `jian-dw-test`:

```yaml
services:
  autopilocdemo0819: # Keep this service key unchanged.
    name: jian-dw-test
    displayName: Foundry Autopilot DW Jian DW Test (Python, Activity)
    activity:
      publish:
        agentDisplayName: Foundry Autopilot DW Jian DW Test (Python, Activity)
```

- `name` is the unique Foundry agent name used by `azd deploy`.
- `displayName` is the name shown in Foundry.
- `agentDisplayName` is the name published to Microsoft 365.
- Do not change the `autopilocdemo0819` service key. azd uses it to create environment values such as `AGENT_AUTOPILOCDEMO0819_NAME`, and the postdeploy hook uses the same key to grant model access.

Use lowercase letters, numbers, and hyphens for `name`. Keep the display names unique enough for tenant administrators and testers to identify the correct Digital Worker.

> Do this before `azd deploy`. Changing `name` later creates a separate Foundry agent; it does not rename an already deployed agent.

### Step 3: Review the Digital Worker configuration

The Digital Worker settings are declared in [azure.yaml](./azure.yaml):

```yaml
activity:
  useCase: digital_worker
  publish:
    publishScope: tenant
```

- `useCase: digital_worker` enables the blueprint-based Digital Worker deployment flow.
- `publishScope` controls Microsoft 365 distribution. This sample defaults to `tenant`; an explicit `--scope` on the publish command takes precedence.
- Optional Digital Worker controls like `optionalPermissionScopes` and `accessBoundaries` can be configured under `activity.publish` when needed.

The same service defines the runtime settings passed to the hosted-agent
container during `azd deploy`:

```yaml
environmentVariables:
  - name: CONNECTIONS__SERVICE_CONNECTION__SETTINGS__AUTHORITY
    value: https://login.microsoftonline.com/${AZURE_TENANT_ID}
  - name: CONNECTIONS__SERVICE_CONNECTION__SETTINGS__TENANTID
    value: ${AZURE_TENANT_ID}
  - name: AzureOpenAIEndpoint
    value: https://${AZURE_AI_ACCOUNT_NAME}.openai.azure.com/
  - name: ModelDeployment
    value: ${modelName}
```

`azd deploy` resolves `${...}` from the active azd environment and sends these
values as `definition.environment_variables` when it creates the hosted-agent
version. `FOUNDRY_AGENT_DEFAULT_INSTANCE_CLIENT_ID` and
`FOUNDRY_AGENT_BLUEPRINT_CLIENT_ID` are supplied by the Foundry hosted-agent
runtime; they must not be hard-coded in `azure.yaml`.

Before deploying, you can customize:

- **Agent instructions:** [agent.py](./src/hello_world_a365_agent/agent.py) (the `AGENT_PROMPT` constant on `FoundryDigitalWorkerAgent`)
- **MCP tools:** [ToolingManifest.json](./src/hello_world_a365_agent/ToolingManifest.json) - [Learn more](https://learn.microsoft.com/en-us/microsoft-agent-365/tooling-servers-overview)
- **Microsoft 365 metadata:** the `activity.publish` section in [azure.yaml](./azure.yaml)

### Step 4: Provision Azure resources

> **📍 Region availability:** This sample uses [Foundry hosted agents](https://learn.microsoft.com/en-us/azure/foundry/agents/quickstarts/quickstart-hosted-agent?pivots=azd). Your Foundry account and other resources must be in a region where hosted agents are available. At the time of writing, supported regions are:
>
> Australia East, Brazil South, Canada Central, Canada East, East US, East US 2, France Central, Germany West Central, Italy North, Japan East, Korea Central, North Central US, Norway East, Poland Central, South Africa North, South Central US, South India, Southeast Asia, Spain Central, Sweden Central, Switzerland North, UAE North, UK South, West Central US, West US, West US 3.

```powershell
azd provision
```

This creates the Foundry account and project, Azure Container Registry, model deployment, role assignments, and other supporting infrastructure. It does not publish the Digital Worker to Microsoft 365.

### Step 5: Build and deploy the Digital Worker

```powershell
azd deploy
```

The extension performs the hosted-agent deployment flow:

1. Builds and pushes the container image using the remote build configured in `azure.yaml`.
2. Creates a new hosted-agent version.
3. Waits for the deployed version to become ready.
4. Reads the managed Agent Identity Blueprint client ID returned by Foundry.
5. Saves the blueprint client ID in the azd environment for `azd ai agent publish`.
6. Runs `scripts/grant-agent-model-access.ps1` to grant the deployed instance
  identity access to the Azure OpenAI model deployment.

Inspect the resulting environment values:

```powershell
azd env get-values
```

Look for values similar to:

```text
AGENT_AUTOPILOCDEMO0819_NAME
AGENT_AUTOPILOCDEMO0819_PROJECT_ENDPOINT
AGENT_AUTOPILOCDEMO0819_BLUEPRINT_CLIENT_ID
AGENT_AUTOPILOCDEMO0819_INSTANCE_IDENTITY_PRINCIPAL_ID
```

> After `azd deploy`, the Digital Worker definition and its managed blueprint exist in Foundry, but no personal Digital Worker instances exist yet. Instances are created through the Microsoft 365/Teams activation flow after publishing.

### Step 6: Publish to Microsoft 365

Publish using the scope configured in `azure.yaml` (`tenant` in this sample):

```powershell
azd ai agent publish
```

The extension reads the deployed agent name, project endpoint, blueprint client ID, and Microsoft 365 metadata from the azd project. It then calls the Digital Worker publish API using the current publish payload contract.

An explicit command-line scope overrides `activity.publish.publishScope`:

```powershell
# Publish through the tenant catalog and require tenant-admin approval
azd ai agent publish --scope tenant

```

Use `--debug` to log the final publish URL and JSON request body when troubleshooting:

```powershell
azd ai agent publish --debug
```

### Step 7: Complete activation in Microsoft 365

The next action depends on the publish scope.

#### Tenant scope

Tenant publish submits the Digital Worker for tenant administration. The command prints the approval URL and does not print an install link before approval.

1. Open [Requested agents in the Microsoft 365 admin center](https://admin.cloud.microsoft/?#/agents/all/requested).
2. Locate the Digital Worker request.
3. Select **Approve request and activate**.
4. After approval, users can open the Digital Worker in Teams and create their personal instances.

![Find your Digital Worker request in Agent 365](image.png)

![Approve and activate the Digital Worker](image-1.png)

---

## 🏗️ Architecture Overview

The new azd extension orchestrates four key components to create a fully functional Digital Worker:

### 1️⃣ Creating a Foundry Project

Creates a Foundry project configured to support hosted agents with appropriate permissions on an Azure Container Registry for building and storing Docker images.

📚 [Learn more about prerequisites](https://github.com/microsoft/container_agents_docs?tab=readme-ov-file#11---prerequisites)

### 2️⃣ Building a Hosted Agent Docker Image

Compiles the Python sample into a Docker container and registers it as a hosted agent with the Foundry project.

📚 [Learn more about building agents](https://github.com/microsoft/container_agents_docs?tab=readme-ov-file#14---build-agent-image)

### 3️⃣ Creating the Agent

Creates the hosted agent using the Docker image above. Foundry creates and manages the agent identity blueprint as part of this operation.

📚 [Learn more about agent deployment](https://github.com/microsoft/container_agents_docs?tab=readme-ov-file#step-2-deploy-agent)

### 4️⃣ Publishing to Microsoft 365

Publishes the application to Microsoft 365 via the Foundry API, creating a hireable autopilot agent with:

- Digital worker metadata
- Agent blueprint ID
- Autopilot designation

For tenant scope, an administrator approves and activates the Digital Worker before users create instances. For shared scope, publishing returns an install link, but the first instance request can still require template activation by a tenant admin.

---

## 📜 Hosted Agent Logs

If you receive an error, the response will include a `FOUNDRY_AGENT_SESSION_ID`. Use it to stream the hosted agent's session logs:

```bash
curl -N \
  -H "Authorization: Bearer $TOKEN" \
  -H "Accept: text/event-stream" \
  -H "Cache-Control: no-cache" \
  -H "Foundry-Features: HostedAgents=V1Preview" \
"https://$AZURE_AI_ACCOUNT_NAME.services.ai.azure.com/api/projects/$AZURE_AI_PROJECT_NAME/agents/$agentName/sessions/$SESSION_NAME:logstream?api-version=2025-11-15-preview"
```

---

## 📖 Additional Resources

- [Foundry Container Agents Documentation](https://github.com/microsoft/container_agents_docs)
- [Azure Developer CLI Documentation](https://learn.microsoft.com/azure/developer/azure-developer-cli/)
- [Agent Blueprint Configuration](https://dev.teams.microsoft.com/tools/agent-blueprint)

---

## 🤝 Support

For issues or questions, please refer to the official documentation or contact your Azure administrator.
