# Nehemiah Protect v0.8 - review and explicitly approved Defender maintenance.
[CmdletBinding(SupportsShouldProcess=$true,ConfirmImpact='High')]
param(
 [ValidateSet('Review','Apply')][string]$Mode='Review',
 [ValidateSet('SignatureUpdate','QuickScan')][string[]]$Task=@(),
 [string]$ApprovalReference,
 [string]$LogDirectory=(Join-Path $PSScriptRoot '../Logs')
)
$ErrorActionPreference='Stop'
if($env:OS -ne 'Windows_NT'){throw 'Windows required.'}
if($Mode -eq 'Apply'){
 if([string]::IsNullOrWhiteSpace($ApprovalReference) -or !$Task.Count){throw 'Specify approved tasks and client approval reference.'}
 $admin=([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
 if(!$admin){throw 'Administrator session required.'}
}
New-Item -ItemType Directory -Path $LogDirectory -Force | Out-Null
$log=Join-Path $LogDirectory ("Protect-"+$env:COMPUTERNAME+"-"+[guid]::NewGuid()+".csv")
function Record($area,$state,$detail){
 [pscustomobject]@{Timestamp=(Get-Date -Format o);Computer=$env:COMPUTERNAME;Area=$area;Mode=$Mode;State=$state;Detail=$detail;Approval=$ApprovalReference} | Export-Csv -LiteralPath $log -Append -NoTypeInformation -Encoding UTF8
}
try{
 foreach($f in Get-NetFirewallProfile -ErrorAction Stop){Record 'Firewall' 'Observed' "$($f.Name): $($f.Enabled)"}
}catch{Record 'Firewall' 'Unverified' $_.Exception.Message}
try{
 $s=Get-MpComputerStatus -ErrorAction Stop
 Record 'Defender' 'Observed' "Active mode: $($s.AMRunningMode); real-time: $($s.RealTimeProtectionEnabled); signature date: $($s.AntivirusSignatureLastUpdated)"
}catch{Record 'Defender' 'Unverified' $_.Exception.Message; $s=$null}
try{
 $p=Get-MpPreference -ErrorAction Stop
 Record 'PUA protection' 'Observed' ([string]$p.PUAProtection)
}catch{Record 'PUA protection' 'Unverified' $_.Exception.Message}
try{
 $u=Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
 Record 'UAC' 'Observed' "EnableLUA: $($u.EnableLUA)"
}catch{Record 'UAC' 'Unverified' $_.Exception.Message}
foreach($t in ($Task | Select-Object -Unique)){
 if($Mode -eq 'Review'){Record $t 'Preview' 'No changes requested.';continue}
 if(!$s -or $s.AMRunningMode -ne 'Normal' -or !$s.AntivirusEnabled){Record $t 'Skipped' 'Active Defender antivirus not confirmed.';continue}
 if(!$PSCmdlet.ShouldProcess($env:COMPUTERNAME,$t)){Record $t 'Skipped' 'Not confirmed.';continue}
 try{
  switch($t){
   'SignatureUpdate' {Update-MpSignature -ErrorAction Stop; $after=Get-MpComputerStatus; Record $t 'Command completed' "Signature date: $($after.AntivirusSignatureLastUpdated)"}
   'QuickScan' {Start-MpScan -ScanType QuickScan -ErrorAction Stop; Record $t 'Command completed' 'Review scan history and detections; this is not proof of malware absence.'}
  }
 }catch{Record $t 'Failed' $_.Exception.Message}
}
Write-Host "Security activity log: $log"
