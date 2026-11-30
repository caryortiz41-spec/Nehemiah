# Nehemiah Watch -- separate authorized Defender scheduling pilot.
[CmdletBinding(SupportsShouldProcess=$true,ConfirmImpact='High')]
param(
 [ValidateSet('Preview','Register','Remove')][string]$Mode='Preview',
 [string]$ApprovalReference
)
$ErrorActionPreference='Stop'
if($env:OS -ne 'Windows_NT'){throw 'Windows required.'}
$name='Nehemiah-Defender-v1'
$description='Nehemiah Watch v1: daily Defender signature update and quick scan at 03:00.'
$payload=@'
$ErrorActionPreference='Stop'
try {
 $s=Get-MpComputerStatus -ErrorAction Stop
 if($s.AMRunningMode -ne 'Normal' -or !$s.AntivirusEnabled){throw 'Active Defender antivirus not confirmed.'}
 Update-MpSignature -ErrorAction Stop
 Start-MpScan -ScanType QuickScan -ErrorAction Stop
 exit 0
} catch { Write-Error $_ -ErrorAction Continue; exit 1 }
'@
$encoded=[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($payload))
$exe=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$arguments='-NoProfile -NonInteractive -EncodedCommand '+$encoded
if($Mode -eq 'Preview'){
 [pscustomobject]@{Task=$name;Frequency='Daily';LocalTime='03:00';Account='SYSTEM';Action=$payload;Changes='None'}
 return
}
if([string]::IsNullOrWhiteSpace($ApprovalReference)){throw 'Document client authorization before changing scheduled tasks.'}
$admin=([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if(!$admin){throw 'Administrator session required.'}
$existing=@(Get-ScheduledTask -TaskPath '\' -ErrorAction Stop | Where-Object TaskName -eq $name)
if($Mode -eq 'Remove'){
 if(!$existing.Count){return}
 $task=$existing[0]
 if($task.Description -ne $description -or @($task.Actions).Count -ne 1 -or $task.Actions[0].Execute -ne $exe -or $task.Actions[0].Arguments -ne $arguments){throw 'Existing task does not match Nehemiah definition; review manually.'}
 if($PSCmdlet.ShouldProcess($name,'Remove Nehemiah Defender schedule')){
  Unregister-ScheduledTask -TaskName $name -TaskPath '\' -Confirm:$false -ErrorAction Stop
 }
 return
}
if($existing.Count){throw 'Task name already exists; no overwrite performed.'}
$s=Get-MpComputerStatus -ErrorAction Stop
if($s.AMRunningMode -ne 'Normal' -or !$s.AntivirusEnabled){throw 'Active Defender antivirus not confirmed.'}
if(!$PSCmdlet.ShouldProcess($name,'Register daily Defender maintenance at 03:00')){return}
$action=New-ScheduledTaskAction -Execute $exe -Argument $arguments
$trigger=New-ScheduledTaskTrigger -Daily -At ([datetime]::Today.AddHours(3))
$principal=New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest
$settings=New-ScheduledTaskSettingsSet -MultipleInstances IgnoreNew -ExecutionTimeLimit (New-TimeSpan -Hours 2)
Register-ScheduledTask -TaskName $name -TaskPath '\' -Description $description -Action $action -Trigger $trigger -Principal $principal -Settings $settings -ErrorAction Stop | Out-Null
Write-Host "Registered $name. Authorization: $ApprovalReference."
Write-Host 'Review Defender scan history and detections separately. Existing native schedules are unchanged.'
