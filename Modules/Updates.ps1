# Nehemiah Updates v0.9.8 -- assessment only
[CmdletBinding()]
param([ValidateSet('Review')][string]$Mode='Review',
 [string]$LogDirectory=(Join-Path $PSScriptRoot '../Logs'))
$ErrorActionPreference='Stop'
if($env:OS -ne 'Windows_NT'){throw 'Windows required.'}
New-Item -ItemType Directory -Path $LogDirectory -Force | Out-Null
$log=Join-Path $LogDirectory ('Updates-'+$env:COMPUTERNAME+'-'+[guid]::NewGuid()+'.csv')
function Record($source,$state,$id,$title,$detail){
 [pscustomobject]@{Timestamp=(Get-Date -Format o);Computer=$env:COMPUTERNAME;Source=$source;State=$state;ID=$id;Title=$title;Detail=$detail} |
 Export-Csv -LiteralPath $log -Append -NoTypeInformation -Encoding UTF8
}
# Use the configured Windows Update service. No download or install API invoked.
try{
 $session=New-Object -ComObject Microsoft.Update.Session
 $searcher=$session.CreateUpdateSearcher()
 $result=$searcher.Search("IsInstalled=0 and IsHidden=0 and Type='Software'")
 if($result.ResultCode -ne 2){Record 'Windows Update' 'Incomplete' '' '' ('Search result code: '+$result.ResultCode)}
 foreach($update in $result.Updates){
  Record 'Windows Update' 'Offered' $update.Identity.UpdateID $update.Title ('KB: '+($update.KBArticleIDs -join ',')+'; revision: '+$update.Identity.RevisionNumber+'; severity: '+$update.MsrcSeverity)
 }
 if($result.ResultCode -eq 2 -and $result.Updates.Count -eq 0){Record 'Windows Update' 'No offers returned' '' '' 'Configured service returned no matching software updates; not proof of compliance.'}
}catch{Record 'Windows Update' 'Unverified' '' '' $_.Exception.Message}
# Do not invoke winget upgrade: review availability without accepting agreements,
# refreshing sources or installing software. Administrator can review separately.
try{
 $command=Get-Command winget.exe -CommandType Application -ErrorAction Stop
 $version=& $command.Source --version 2>&1
 if($LASTEXITCODE -ne 0){throw 'WinGet version check failed.'}
 Record 'WinGet' 'Available' '' 'WinGet' ($version -join ' ')
 Record 'WinGet' 'Manual review required' '' '' 'Run winget list --upgrade-available in the authorized user session; review source terms and offered packages. No installation requested.'
}catch{Record 'WinGet' 'Unverified' '' '' $_.Exception.Message}
try{
 $pending=(New-Object -ComObject Microsoft.Update.SystemInfo).RebootRequired
 Record 'Windows Update' 'Observed' '' 'Update restart required' ([string]$pending)
}catch{Record 'Windows Update' 'Unverified' '' 'Update restart status' $_.Exception.Message}
Write-Host "Update assessment log: $log"
