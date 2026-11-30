# Nehemiah Watch v0.9.12 - schedule proposal only; no task registration.
[CmdletBinding()]
param([string]$OutputDirectory=(Join-Path $PSScriptRoot '../Logs'))
$ErrorActionPreference='Stop'
if($env:OS -ne 'Windows_NT'){throw 'Windows required.'}
New-Item -ItemType Directory -Path $OutputDirectory -Force | Out-Null
$rows=@(
 [pscustomobject]@{Activity='Restore point';Frequency='Every 2 days';PreferredTime='02:00';Implementation='Separate approved scheduling pilot';Prerequisite='System Protection enabled and recovery verified'}
 [pscustomobject]@{Activity='Defender updates';Frequency='Automatic';PreferredTime='Windows managed';Implementation='Review native configuration or separate approved daily maintenance pilot';Prerequisite='Active Defender provider'}
 [pscustomobject]@{Activity='Defender quick scan';Frequency='Daily';PreferredTime='Outside business hours';Implementation='Review native configuration or separate approved daily maintenance pilot';Prerequisite='Active Defender provider'}
 [pscustomobject]@{Activity='Backup verification';Frequency='Daily';PreferredTime='After backup';Implementation='Manual or provider integration';Prerequisite='Backup product and destination verified'}
 [pscustomobject]@{Activity='Storage optimization';Frequency='Windows managed';PreferredTime='Outside business hours';Implementation='Review native configuration';Prerequisite='Healthy storage'}
 [pscustomobject]@{Activity='Maintenance review';Frequency='Weekly';PreferredTime='Agreed maintenance window';Implementation='Manual review';Prerequisite='Client authorization'}
)
$file=Join-Path $OutputDirectory ("Watch-plan-"+$env:COMPUTERNAME+"-"+[guid]::NewGuid()+".csv")
$rows | Export-Csv -LiteralPath $file -NoTypeInformation -Encoding UTF8
Write-Host "Proposed schedule: $file"
Write-Host 'No scheduled tasks were created or changed.'

try {
 $tasks=@(Get-ScheduledTask -TaskPath '\' -ErrorAction Stop | Where-Object TaskName -in @('Nehemiah-RestorePoint-v1','Nehemiah-Defender-v1'))
 foreach($task in $tasks){
  $info=Get-ScheduledTaskInfo -InputObject $task -ErrorAction Stop
  [pscustomobject]@{Task=$task.TaskName;State=$task.State;LastRun=$info.LastRunTime;LastResult=$info.LastTaskResult;NextRun=$info.NextRunTime;MissedRuns=$info.NumberOfMissedRuns} |
   Export-Csv -LiteralPath ($file -replace '\.csv$','-status.csv') -Append -NoTypeInformation -Encoding UTF8
  Write-Host ('Schedule found: '+$task.TaskName+'; verify task definition and actual maintenance evidence separately.')
 }
 if(!$tasks.Count){Write-Host 'No Nehemiah maintenance schedules found.'}
}catch{Write-Warning ('Scheduled task status unverified: '+$_.Exception.Message)}
