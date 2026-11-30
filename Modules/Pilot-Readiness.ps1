# Local readiness evidence only. Does not modify Windows or run an audit.
[CmdletBinding()]
param([string]$Root=(Split-Path $PSScriptRoot -Parent))
$ErrorActionPreference='Stop'
$rows=New-Object System.Collections.Generic.List[object]
function Record($check,$state,$detail){
 $rows.Add([pscustomobject]@{Check=$check;State=$state;Detail=$detail})
}
try{
 & (Join-Path $Root 'Modules/Startup-Check.ps1') -Root $Root | Out-Null
 Record 'Package prerequisites' 'Pass' 'Required startup files present.'
}catch{Record 'Package prerequisites' 'Failed' $_.Exception.Message}
try{
 $result=& (Join-Path $Root 'Modules/Verify-Package.ps1') -Root $Root
 Record 'Package integrity' 'Pass' ($result -join ' ')
}catch{Record 'Package integrity' 'Unverified' $_.Exception.Message}
if($env:OS -eq 'Windows_NT'){
 Record 'Operating system' 'Observed' ([Environment]::OSVersion.VersionString)
 if($PSVersionTable.PSEdition -eq 'Desktop' -and $PSVersionTable.PSVersion.Major -eq 5 -and $PSVersionTable.PSVersion.Minor -ge 1){
  Record 'Windows PowerShell' 'Pass' $PSVersionTable.PSVersion.ToString()
 }else{Record 'Windows PowerShell' 'Review' 'Use Windows PowerShell 5.1 for the pilot.'}
 foreach($name in @('Get-CimInstance','Get-NetFirewallProfile','Get-MpComputerStatus','Get-PhysicalDisk','Get-ScheduledTask','Get-ComputerRestorePoint')){
  if(Get-Command $name -ErrorAction SilentlyContinue){Record $name 'Available' 'Command discovered; execution and permissions not tested.'}
  else{Record $name 'Unverified' 'Command unavailable in this session.'}
 }
}else{Record 'Operating system' 'Not tested' 'Windows required for functional validation.'}
Record 'Production release' 'Blocked' 'Windows functional validation and client authorization outstanding.'
$rows.ToArray()
