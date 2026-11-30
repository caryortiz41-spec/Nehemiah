# Parse source without executing Windows maintenance scripts.
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$files=@(Get-ChildItem -LiteralPath $root -File -Filter '*.ps1'; Get-ChildItem -LiteralPath (Join-Path $root 'Modules') -File -Filter '*.ps1'; Get-ChildItem -LiteralPath $PSScriptRoot -File -Filter '*.ps1')
$failures=0
foreach($file in $files){
 $tokens=$null; $errors=$null
 $null=[System.Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$tokens,[ref]$errors)
 if($errors.Count){
  $failures++
  foreach($err in $errors){Write-Host ("FAIL "+$file.Name+':'+$err.Extent.StartLineNumber+' '+$err.Message)}
 }else{Write-Host ('PASS '+$file.Name)}
}
Write-Host "Parsed $($files.Count) scripts; failures: $failures"
if($failures){exit 1}
& (Join-Path $PSScriptRoot 'Test-Findings.ps1')

& (Join-Path $PSScriptRoot 'Test-History.ps1')

& (Join-Path $PSScriptRoot 'Test-Startup.ps1')

& (Join-Path $PSScriptRoot 'Test-Package.ps1')

& (Join-Path $PSScriptRoot 'Test-Readiness.ps1')
