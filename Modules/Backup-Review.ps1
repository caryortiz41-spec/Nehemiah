# Backup evidence review; no backup or restore operations are initiated.
[CmdletBinding()]
param([string]$LogDirectory=(Join-Path $PSScriptRoot '../Logs'))
$ErrorActionPreference='Stop'
if($env:OS -ne 'Windows_NT'){throw 'Windows required.'}
New-Item -ItemType Directory -Path $LogDirectory -Force | Out-Null
$log=Join-Path $LogDirectory ('Backup-review-'+$env:COMPUTERNAME+'-'+[guid]::NewGuid().ToString('N')+'.csv')
function Record($area,$state,$detail){
 [pscustomobject]@{Timestamp=(Get-Date -Format o);Computer=$env:COMPUTERNAME;Area=$area;State=$state;Detail=$detail} | Export-Csv -LiteralPath $log -Append -NoTypeInformation -Encoding UTF8
}
try{
 $services=@(Get-Service -ErrorAction Stop | Where-Object {$_.DisplayName -match 'Synology|Active Backup|Windows Backup'})
 foreach($service in $services){Record 'Backup service' 'Observed' ($service.DisplayName+': '+$service.Status)}
 if(!$services.Count){Record 'Backup service' 'Unverified' 'No matching service found; other backup methods may exist.'}
}catch{Record 'Backup service' 'Unverified' $_.Exception.Message}
try{
 $events=@(Get-WinEvent -FilterHashtable @{LogName='Microsoft-Windows-Backup';StartTime=(Get-Date).AddDays(-30)} -MaxEvents 30 -ErrorAction Stop)
 foreach($event in $events){Record 'Windows Backup event' 'Observed' ($event.TimeCreated.ToString('o')+'; ID='+$event.Id+'; level='+$event.LevelDisplayName)}
}catch{Record 'Windows Backup events' 'Unverified' $_.Exception.Message}
Record 'Recovery readiness' 'Unverified' 'Verify provider-side last successful job, destination, coverage and test restore. Running services or events alone do not prove recoverability.'
Write-Host "Backup evidence: $log"
