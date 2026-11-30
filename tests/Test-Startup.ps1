# Test startup checks without launching the Windows GUI.
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
$check=Join-Path $root 'Modules/Startup-Check.ps1'
& $check -Root $root
Write-Host 'PASS complete source package'
$failed=$false
try{& $check -Root (Join-Path $root 'tests')}catch{
 if($_.Exception.Message -like 'Incomplete Nehemiah package*'){$failed=$true}else{throw}
}
if(!$failed){throw 'Incomplete package was accepted.'}
Write-Host 'PASS incomplete package rejected'
Write-Host 'Startup assertions passed: 2'
