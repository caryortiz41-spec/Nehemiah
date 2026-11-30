# Read-only RustDesk inventory and installer evidence. No execution of installer.
[CmdletBinding()]
param([string]$LogDirectory=(Join-Path $PSScriptRoot '../Logs'))
$ErrorActionPreference='Stop'
if($env:OS -ne 'Windows_NT'){throw 'Windows required.'}
New-Item -ItemType Directory -Path $LogDirectory -Force | Out-Null
$log=Join-Path $LogDirectory ('Connect-review-'+$env:COMPUTERNAME+'-'+[guid]::NewGuid()+'.csv')
function Record($area,$state,$detail){
 [pscustomobject]@{Timestamp=(Get-Date -Format o);Computer=$env:COMPUTERNAME;Area=$area;State=$state;Detail=$detail} | Export-Csv -LiteralPath $log -Append -NoTypeInformation -Encoding UTF8
}
$expected='523ba0efbf62a21739961b62c7daaffb44d3da86139c546b364fd4e1333ed249'
$paths=@((Join-Path $PSScriptRoot '../rustdesk-1.5.3-x86_64.exe'),(Join-Path $PSScriptRoot '../../rustdesk-1.5.3-x86_64.exe'))
$found=$false
foreach($path in $paths){
 if(!(Test-Path -LiteralPath $path -PathType Leaf)){continue}
 $found=$true
 try{
  $hash=(Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
  $signature=Get-AuthenticodeSignature -LiteralPath $path
  $match=if($hash -eq $expected){'Matches independently published package checksum'}else{'Mismatch - do not execute'}
  if($signature.Status -ne 'Valid'){ $match='Unverified signature - do not execute' }
  if($hash -ne $expected){ $match='Mismatch - do not execute' }
  Record 'Installer' $match ('SHA256='+$hash+'; signature status='+$signature.Status+'; signer='+$signature.SignerCertificate.Subject)
 }catch{Record 'Installer' 'Unverified' $_.Exception.Message}
}
if(!$found){Record 'Installer' 'Unverified' 'Installer not found in expected pilot or USB root locations.'}
try{
 $apps=@(Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object DisplayName -like 'RustDesk*')
 foreach($app in $apps){Record 'Installed application' 'Observed' ($app.DisplayName+' '+$app.DisplayVersion)}
 if(!$apps.Count){Record 'Installed application' 'Unverified' 'No matching machine-wide uninstall record found.'}
 $service=Get-Service -Name RustDesk -ErrorAction SilentlyContinue
 if($service){Record 'Service' 'Observed' ([string]$service.Status)}else{Record 'Service' 'Unverified' 'No matching service found.'}
}catch{Record 'Installation' 'Unverified' $_.Exception.Message}
Record 'Enrollment' 'Manual verification required' 'Confirm displayed ID and client authorization through visible RustDesk interface. No credentials or configuration files accessed.'
Write-Host "Remote support review: $log"
