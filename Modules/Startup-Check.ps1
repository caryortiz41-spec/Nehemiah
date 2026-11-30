# Read-only startup preflight. No execution policy or system settings changed.
[CmdletBinding()]
param([string]$Root=(Split-Path $PSScriptRoot -Parent))
$ErrorActionPreference='Stop'
$required=@('Nehemiah.ps1','Nehemiah-GUI.ps1','Modules/ExtendedAudit.ps1','Modules/Findings.ps1','Modules/Restore.ps1','Modules/Protect.ps1','Modules/Updates.ps1','Modules/Applications.ps1','Modules/Watch.ps1','Modules/History.ps1','Modules/Backup-Review.ps1','Modules/Connect-Review.ps1','Modules/Connect-Record.ps1','Modules/Connect-Enrollment.md','Configuration/TEST-001.json','Modules/Verify-Package.ps1','Modules/Pilot-Readiness.ps1','ADMIN-GUIDE.md')
$missing=@($required | Where-Object {!(Test-Path -LiteralPath (Join-Path $Root $_) -PathType Leaf)})
if($missing.Count){throw ('Incomplete Nehemiah package. Missing: '+($missing -join ', '))}
$profile=Get-Content -LiteralPath (Join-Path $Root 'Configuration/TEST-001.json') -Raw | ConvertFrom-Json
if($profile.client_id -ne 'TEST-001'){throw 'Invalid test client configuration.'}
Write-Output 'Startup package prerequisites present. This check does not establish file authenticity or Windows compatibility.'
