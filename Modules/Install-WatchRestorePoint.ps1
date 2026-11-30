# Nehemiah Watch v0.9.11 -- separate approved scheduling pilot.
[CmdletBinding(SupportsShouldProcess=$true,ConfirmImpact='High')]
param(
 [ValidateSet('Preview','Register','Remove')][string]$Mode='Preview',
 [string]$ApprovalReference,
 [string]$RecoveryVerification
)
$ErrorActionPreference='Stop'
if($env:OS -ne 'Windows_NT'){throw 'Windows required.'}
$name='Nehemiah-RestorePoint-v1'
$description='Nehemiah Watch v1: verified restore point every two days at 02:00.'
# Fixed inline payload: never run a script from a removable or user-writable path as SYSTEM.
$payload=@'
$ErrorActionPreference='Stop'
try {
 $description='Nehemiah-Watch-'+[guid]::NewGuid().ToString('N')
 Checkpoint-Computer -Description $description -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
 if(!(Get-ComputerRestorePoint -ErrorAction Stop | Where-Object Description -eq $description)){throw 'Restore point not verified.'}
 exit 0
} catch { Write-Error $_ -ErrorAction Continue; exit 1 }
'@
$encoded=[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($payload))
$exe=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$arguments='-NoProfile -NonInteractive -EncodedCommand '+$encoded
if($Mode -eq 'Preview'){
 [pscustomobject]@{Task=$name;Frequency='Every 2 days';LocalTime='02:00';Account='SYSTEM';Action=$payload;Changes='None'}
 return
}
if([string]::IsNullOrWhiteSpace($ApprovalReference)){throw 'Document client authorization before changing scheduled tasks.'}
$admin=([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if(!$admin){throw 'Administrator session required.'}
$existing=@(Get-ScheduledTask -TaskPath '\' -ErrorAction Stop | Where-Object TaskName -eq $name)
if($Mode -eq 'Remove'){
 if(!$existing.Count){Write-Host 'Nehemiah restore point task not present.';return}
 $task=$existing[0]
 if($task.Description -ne $description -or @($task.Actions).Count -ne 1 -or $task.Actions[0].Execute -ne $exe -or $task.Actions[0].Arguments -ne $arguments){throw 'Existing task does not match Nehemiah definition; review manually.'}
 if($PSCmdlet.ShouldProcess($name,'Remove Nehemiah restore point schedule')){
  Unregister-ScheduledTask -TaskName $name -TaskPath '\' -Confirm:$false -ErrorAction Stop
 }
 return
}
if([string]::IsNullOrWhiteSpace($RecoveryVerification)){throw 'Document verified backup and recovery readiness.'}
if($existing.Count){throw 'Task name already exists; no overwrite performed.'}
if(!$PSCmdlet.ShouldProcess($name,'Register restore point schedule every two days at 02:00')){return}
$action=New-ScheduledTaskAction -Execute $exe -Argument $arguments
$trigger=New-ScheduledTaskTrigger -Daily -DaysInterval 2 -At ([datetime]::Today.AddHours(2))
$principal=New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
$settings=New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Hours 1)
Register-ScheduledTask -TaskName $name -TaskPath '\' -Description $description -Action $action -Trigger $trigger -Principal $principal -Settings $settings -ErrorAction Stop | Out-Null
Write-Host "Registered $name. Authorization: $ApprovalReference. Recovery reference: $RecoveryVerification."
Write-Host 'Verify first scheduled execution and restore point. No System Protection settings or frequency limits were changed.'
