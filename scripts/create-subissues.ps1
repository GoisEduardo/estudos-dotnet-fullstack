<#
.SYNOPSIS
    Cria sub-issues vinculadas a um parent issue e adiciona ao GitHub Project.

.DESCRIPTION
    Automatiza a criação de cards filhos para entrega contínua dentro de uma semana/fase.
    Uso: .\create-subissues.ps1 -ParentIssue 1 -SubIssues @(@{Title="1.1 Infra"; Body="..."}, @{Title="1.2 Liquibase"; Body="..."})

.PARAMETER ParentIssue
    Número da issue parent (ex: 1)

.PARAMETER SubIssues
    Array de hashtables com Title e Body (opcional: Labels, Assignees)

.PARAMETER ProjectNumber
    Número do project (padrão: 8)

.PARAMETER Owner
    Owner do repo (padrão: GoisEduardo)

.PARAMETER Repo
    Nome do repo (padrão: estudos-dotnet-fullstack)

.EXAMPLE
    $subs = @(
        @{Title="[Semana 2.1] Keycloak Realm Setup"; Body="..."}
        @{Title="[Semana 2.2] JWT Token Validation"; Body="..."}
    )
    .\create-subissues.ps1 -ParentIssue 2 -SubIssues $subs
#>

param(
    [Parameter(Mandatory=$true)]
    [int]$ParentIssue,

    [Parameter(Mandatory=$true)]
    [hashtable[]]$SubIssues,

    [int]$ProjectNumber = 8,
    [string]$Owner = "GoisEduardo",
    [string]$Repo = "estudos-dotnet-fullstack"
)

$GH = "C:\Program Files\GitHub CLI\gh.exe"
$created = @()

foreach ($sub in $SubIssues) {
    $title = $sub.Title
    $body  = $sub.Body ?? ""
    $labels = if ($sub.Labels) { "-l $($sub.Labels -join ' -l ')" } else { "" }

    Write-Host "Criando: $title" -ForegroundColor Cyan

    # Cria issue
    $issueUrl = & $GH issue create --repo "$Owner/$Repo" --title "$title" --body "$body" $labels 2>&1
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Falha ao criar $title: $issueUrl"
        continue
    }

    # Extrai número da issue
    $issueNum = [regex]::Match($issueUrl, '/issues/(\d+)$').Groups[1].Value
    Write-Host "  Criada #$issueNum" -ForegroundColor Green

    # Vincula ao parent
    & $GH issue edit $issueNum --repo "$Owner/$Repo" --parent $ParentIssue | Out-Null

    # Adiciona ao project
    $itemId = & $GH project item-add $ProjectNumber --owner $Owner --url "https://github.com/$Owner/$Repo/issues/$issueNum" 2>&1
    if ($LASTEXITCODE -eq 0) {
        Write-Host "  Adicionada ao project" -ForegroundColor Green
    }

    # Define status Ready
    & $GH project item-edit $ProjectNumber --owner $Owner --url "https://github.com/$Owner/$Repo/issues/$issueNum" --field "Status" --value "Ready" | Out-Null

    $created += @{ Number = [int]$issueNum; Title = $title; Url = $issueUrl.Trim() }
}

# Move primeira sub-issue para In Progress
if ($created.Count -gt 0) {
    $first = $created[0]
    & $GH project item-edit $ProjectNumber --owner $Owner --url $first.Url --field "Status" --value "In Progress" | Out-Null
    Write-Host "`nPrimeira sub-issue (#$($first.Number)) movida para In Progress" -ForegroundColor Yellow
}

Write-Host "`n=== Resumo ===" -ForegroundColor Cyan
$created | ForEach-Object { Write-Host "  #$($_.Number) $($_.Title) - $($_.Url)" }