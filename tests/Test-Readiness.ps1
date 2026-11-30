$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$rows=@(& (Join-Path $root 'Modules/Pilot-Readiness.ps1') -Root $root)
if(!@($rows | Where-Object {$_.Check -eq 'Package prerequisites' -and $_.State -eq 'Pass'}).Count){throw 'Expected package prerequisites pass.'}
Write-Host 'PASS readiness prerequisite detection'
if(!@($rows | Where-Object {$_.Check -eq 'Production release' -and $_.State -eq 'Blocked'}).Count){throw 'Release gate missing.'}
Write-Host 'PASS production release remains blocked'
if($env:OS -ne 'Windows_NT'){
 if(!@($rows | Where-Object {$_.Check -eq 'Operating system' -and $_.State -eq 'Not tested'}).Count){throw 'Non-Windows environment incorrectly verified.'}
 Write-Host 'PASS non-Windows functional status'
 Write-Host 'Readiness assertions passed: 3'
}else{Write-Host 'Readiness assertions passed: 2'}
