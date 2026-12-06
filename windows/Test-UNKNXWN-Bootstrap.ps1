[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot
$bootstrap = Join-Path $PSScriptRoot "New-UNKNXWNProject.ps1"
$diagnostic = Join-Path $PSScriptRoot "Run-UNKNXWN-Diagnostics.ps1"
$testRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("UNKNXWN-M001-" + [guid]::NewGuid().ToString("N"))

function Assert-True {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw "TEST FAILED: $Message" }
}

try {
    New-Item -ItemType Directory -Path $testRoot -Force | Out-Null

    $projectRoot = Join-Path $testRoot "CI-Pilot"
    & $bootstrap -ProjectName "CI Pilot" -Destination $testRoot | Out-Null

    Assert-True (Test-Path -LiteralPath $projectRoot -PathType Container) "Project folder was not created."
    $projectFile = Join-Path $projectRoot "05-ProjectData\project.json"
    Assert-True (Test-Path -LiteralPath $projectFile -PathType Leaf) "Project metadata was not created."

    $project = Get-Content -LiteralPath $projectFile -Raw | ConvertFrom-Json
    Assert-True ($project.schemaVersion -eq "1.0.0") "Unexpected project schema version."
    Assert-True ($project.studio -eq "UNKNXWN Studios") "Studio identity is incorrect."
    Assert-True (-not [string]::IsNullOrWhiteSpace($project.projectId)) "Project ID is missing."

    $requiredFolders = @(
        "01-Development\Scripts",
        "01-Development\Storyboards",
        "02-World\Characters",
        "02-World\Locations",
        "02-World\Props",
        "03-Production\Shots",
        "03-Production\Audio",
        "03-Production\References",
        "04-Post\Renders",
        "04-Post\Exports",
        "05-ProjectData",
        "Logs"
    )
    foreach ($folder in $requiredFolders) {
        Assert-True (Test-Path -LiteralPath (Join-Path $projectRoot $folder) -PathType Container) "Missing project folder: $folder"
    }

    $overwriteBlocked = $false
    try {
        & $bootstrap -ProjectName "CI Pilot" -Destination $testRoot | Out-Null
    } catch {
        $overwriteBlocked = $_.Exception.Message -match "already exists"
    }
    Assert-True $overwriteBlocked "Bootstrapper did not refuse to overwrite an existing project."

    $diagnosticPath = Join-Path $testRoot "diagnostic.json"
    & $diagnostic -OutputPath $diagnosticPath | Out-Null
    Assert-True (Test-Path -LiteralPath $diagnosticPath -PathType Leaf) "Diagnostic report was not written."
    $report = Get-Content -LiteralPath $diagnosticPath -Raw | ConvertFrom-Json
    Assert-True ($report.Product -eq "UNKNXWN Studios") "Diagnostic product identity is incorrect."
    Assert-True ($null -ne $report.Runtimes) "Runtime inventory is missing."

    Write-Host "PASS: M001 project bootstrap, folder structure, metadata, overwrite protection, and diagnostics."
}
finally {
    if (Test-Path -LiteralPath $testRoot) {
        Remove-Item -LiteralPath $testRoot -Recurse -Force
    }
}
