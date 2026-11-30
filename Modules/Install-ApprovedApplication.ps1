# Explicitly authorized, single-package WinGet upgrade pilot.
[CmdletBinding(SupportsShouldProcess=$true,ConfirmImpact='High')]
param(
 [ValidateSet('Preview','Apply')][string]$Mode='Preview',
 [Parameter(Mandatory=$true)][ValidatePattern('^[A-Za-z0-9][A-Za-z0-9._-]{0,199}$')][string]$PackageID,
 [Parameter(Mandatory=$true)][ValidatePattern('^[A-Za-z0-9][A-Za-z0-9.+_-]{0,99}$')][string]$Version,
 [Parameter(Mandatory=$true)][ValidateSet('winget','msstore')][string]$Source,
 [string]$ApprovalReference,
 [string]$RecoveryVerification,
 [string]$LogDirectory=(Join-Path $PSScriptRoot '../Logs')
)
$ErrorActionPreference='Stop'
if($env:OS -ne 'Windows_NT'){throw 'Windows required.'}
if($Mode -eq 'Apply' -and ([string]::IsNullOrWhiteSpace($ApprovalReference) -or [string]::IsNullOrWhiteSpace($RecoveryVerification))){throw 'Client approval and backup/recovery verification required.'}
New-Item -ItemType Directory -Path $LogDirectory -Force | Out-Null
$log=Join-Path $LogDirectory ('ApplicationUpgrade-'+$env:COMPUTERNAME+'-'+[guid]::NewGuid()+'.csv')
function Record($state,$detail){
 [pscustomobject]@{Timestamp=(Get-Date -Format o);Computer=$env:COMPUTERNAME;Mode=$Mode;PackageID=$PackageID;Version=$Version;Source=$Source;State=$state;Detail=$detail;Approval=$ApprovalReference;RecoveryVerification=$RecoveryVerification} | Export-Csv -LiteralPath $log -Append -NoTypeInformation -Encoding UTF8
}
function Invoke-WinGet([string[]]$Arguments){
 $old=$ErrorActionPreference
 try{
  $ErrorActionPreference='Continue'
  $output=@(& $exe.Source @Arguments 2>&1)
  $code=$LASTEXITCODE
 }finally{$ErrorActionPreference=$old}
 Record 'Command output' ($output | Out-String)
 if($code -ne 0){throw "WinGet exit code $code; review output."}
}
try{
 $exe=Get-Command winget.exe -CommandType Application -ErrorAction Stop
 $identity=@('--id',$PackageID,'--exact','--source',$Source,'--disable-interactivity')
 Invoke-WinGet (@('list')+$identity+@('--upgrade-available'))
 Invoke-WinGet (@('show')+$identity+@('--version',$Version))
 if($Mode -eq 'Preview'){Record 'Preview' 'Review installed version, offered version, publisher and source before approval. No upgrade requested.';return}
 if($Source -ne 'winget'){throw 'Store upgrades require separate manual review.'}
 if(!$PSCmdlet.ShouldProcess($env:COMPUTERNAME,("Upgrade $PackageID to $Version from $Source"))){Record 'Skipped' 'Not confirmed';return}
 # No bulk upgrades, force, silent license acceptance, hash bypass or restart flag.
 Invoke-WinGet (@('upgrade')+$identity+@('--version',$Version))
 Record 'Command completed' 'Review installer output and verify installed version; restart may be required by vendor.'
}catch{Record 'Failed' $_.Exception.Message;throw}
finally{Write-Host "Application upgrade log: $log"}
