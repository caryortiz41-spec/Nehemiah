# Nehemiah application and startup review -- Windows PowerShell 5.1
[CmdletBinding()]
param([ValidateSet('Review')][string]$Mode='Review',
 [string]$LogDirectory=(Join-Path $PSScriptRoot '../Logs'))
$ErrorActionPreference='Stop'
if($env:OS -ne 'Windows_NT'){throw 'Windows required.'}
New-Item -ItemType Directory -Path $LogDirectory -Force | Out-Null
$run=Join-Path $LogDirectory ('Applications-'+$env:COMPUTERNAME+'-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $run | Out-Null
function Record($area,$state,$detail){
 [pscustomobject]@{Timestamp=(Get-Date -Format o);Area=$area;State=$state;Detail=$detail} | Export-Csv -LiteralPath (Join-Path $run 'Status.csv') -Append -NoTypeInformation -Encoding UTF8
}
try{
 $entries=@(Get-CimInstance Win32_StartupCommand -ErrorAction Stop | Select-Object Name,Location,User)
 if($entries.Count){$entries | Export-Csv -LiteralPath (Join-Path $run 'Startup.csv') -NoTypeInformation -Encoding UTF8}
 Record 'Startup' 'Observed' ("Entries returned: "+$entries.Count+"; coverage limited to Win32_StartupCommand; enabled state unverified.")
}catch{Record 'Startup' 'Unverified' $_.Exception.Message}
try{
 $exe=Get-Command winget.exe -CommandType Application -ErrorAction Stop
 # Explicitly launched review; source agreements are not automatically accepted.
 # WinGet can refresh source metadata; do not parse localized display tables.
 $old=$ErrorActionPreference
 try{
  $ErrorActionPreference='Continue'
  $output=@(& $exe.Source list --upgrade-available --disable-interactivity 2>&1)
  $code=$LASTEXITCODE
 }finally{$ErrorActionPreference=$old}
 $output | Out-String | Set-Content -LiteralPath (Join-Path $run 'WinGet-offers.txt') -Encoding UTF8
 if($code -eq 0){Record 'WinGet' 'Review output' 'Review offered versions and sources manually; no installation requested.'}
 else{Record 'WinGet' 'Unverified' ('Exit code '+$code+'; inspect output for source agreements or errors.')}
}catch{Record 'WinGet' 'Unverified' $_.Exception.Message}
Write-Host "Application review: $run"
