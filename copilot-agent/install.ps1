#requires -Version 7
<#
.SYNOPSIS
    Installs the Bracecast account assistant agent into a Dataverse environment.

.DESCRIPTION
    Packs the agent in ./agent into a solution (pac copilot pack), with the
    environment's host filled in where its instructions link to an email draft.
    Imports it with its Dataverse connection reference bound to your connection,
    then links each tool to that connection reference.

    The last step is needed because, when this was written, a solution import left
    this kind of agent's tools without their link to the connection reference, and
    the agent answered "missing connection reference(s)". The script adds only
    links that are missing, so running it again changes nothing.

    Needs the Power Platform CLI (pac) and the Azure CLI (az), both signed in as a
    user who can import solutions in the environment.

.PARAMETER EnvironmentUrl
    The environment's address, for example https://contoso.crm.dynamics.com.

.PARAMETER ConnectionId
    The ID of a Microsoft Dataverse connection in that environment, as
    `pac connection list --environment <url>` shows it.

.EXAMPLE
    ./install.ps1 -EnvironmentUrl https://contoso.crm.dynamics.com -ConnectionId shared-commondataser-00000000-0000-0000-0000-000000000000
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][uri]$EnvironmentUrl,
    [Parameter(Mandatory)][string]$ConnectionId
)

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

$bot = 'brcs_BracecastAccountAssistant'
$reference = "$bot.cr.shared_commondataserviceforapps"
$org = $EnvironmentUrl.GetLeftPart([UriPartial]::Authority)
$work = Join-Path ([IO.Path]::GetTempPath()) "bracecast-agent-$([guid]::NewGuid())"
New-Item -ItemType Directory $work | Out-Null

try {
    # The instructions link to the email draft in this environment: fill its host in on a copy.
    $agent = Join-Path $work 'agent'
    Copy-Item (Join-Path $PSScriptRoot 'agent') $agent -Recurse
    $instructions = Join-Path $agent 'settings.mcs.yml'
    $text = [IO.File]::ReadAllText($instructions).Replace('ENVIRONMENT_HOST', $EnvironmentUrl.Host)
    [IO.File]::WriteAllText($instructions, $text, [Text.UTF8Encoding]::new($true))

    pac copilot pack --publisher-prefix brcs --project-dir $agent --solution-name BracecastAgentSample --output-path $work
    $zip = Join-Path $work 'BracecastAgentSample.zip'

    $settings = Join-Path $work 'settings.json'
    @{
        EnvironmentVariables = @()
        ConnectionReferences = @(@{
            LogicalName  = $reference
            ConnectionId = $ConnectionId
            ConnectorId  = '/providers/Microsoft.PowerApps/apis/shared_commondataserviceforapps'
        })
    } | ConvertTo-Json -Depth 4 | Set-Content $settings

    pac solution import --path $zip --settings-file $settings --environment $org

    $token = az account get-access-token --resource $org --query accessToken -o tsv
    $headers = @{ Authorization = "Bearer $token" }
    $api = "$org/api/data/v9.2"

    $botId = (Invoke-RestMethod "$api/bots?`$select=botid&`$filter=schemaname eq '$bot'" -Headers $headers).value[0].botid
    $referenceId = (Invoke-RestMethod "$api/connectionreferences?`$select=connectionreferenceid&`$filter=connectionreferencelogicalname eq '$reference'" -Headers $headers).value[0].connectionreferenceid
    if (-not $botId -or -not $referenceId) { throw 'The import finished, but the agent or its connection reference is not in the environment.' }

    # Tools are bot components of type 9.
    $tools = (Invoke-RestMethod "$api/botcomponents?`$select=name,botcomponentid&`$filter=_parentbotid_value eq $botId and componenttype eq 9" -Headers $headers).value
    foreach ($tool in $tools) {
        $linked = (Invoke-RestMethod "$api/botcomponents($($tool.botcomponentid))/botcomponent_connectionreference?`$select=connectionreferenceid" -Headers $headers).value
        if ($linked.connectionreferenceid -contains $referenceId) { continue }
        $body = @{ '@odata.id' = "$api/connectionreferences($referenceId)" } | ConvertTo-Json
        Invoke-RestMethod -Method Post "$api/botcomponents($($tool.botcomponentid))/botcomponent_connectionreference/`$ref" -Headers $headers -ContentType 'application/json' -Body $body
        Write-Host "Linked $($tool.name)"
    }
    Write-Host "Installed. Open Copilot Studio, choose the environment and open 'Bracecast account assistant'."
}
finally {
    Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
}
