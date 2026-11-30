# Nehemiah v0.9.9 -- separate, explicitly approved Windows update pilot.
[CmdletBinding(SupportsShouldProcess=$true,ConfirmImpact='High')]
param(
 [ValidateSet('Preview','Apply')][string]$Mode='Preview',
 [Parameter(Mandatory=$true)][guid]$UpdateID,
 [Parameter(Mandatory=$true)][ValidateRange(1,2147483647)][int]$Revision,
 [string]$ApprovalReference,
 [string]$RecoveryVerification,
 [string]$LogDirectory=(Join-Path $PSScriptRoot '../Logs')
)
$ErrorActionPreference='Stop'
if($env:OS -ne 'Windows_NT'){throw 'Windows required.'}
if($Mode -eq 'Apply'){
 if([string]::IsNullOrWhiteSpace($ApprovalReference) -or [string]::IsNullOrWhiteSpace($RecoveryVerification)){throw 'Client approval and backup/recovery verification references required.'}
 $admin=([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
 if(!$admin){throw 'Administrator session required.'}
}
New-Item -ItemType Directory -Path $LogDirectory -Force | Out-Null
$log=Join-Path $LogDirectory ('ApprovedUpdate-'+$env:COMPUTERNAME+'-'+[guid]::NewGuid()+'.csv')
function Record($state,$detail){
 [pscustomobject]@{Timestamp=(Get-Date -Format o);Computer=$env:COMPUTERNAME;Mode=$Mode;UpdateID=$UpdateID;Revision=$Revision;State=$state;Detail=$detail;Approval=$ApprovalReference;RecoveryVerification=$RecoveryVerification} | Export-Csv -LiteralPath $log -Append -NoTypeInformation -Encoding UTF8
}
try{
 $session=New-Object -ComObject Microsoft.Update.Session
 $searcher=$session.CreateUpdateSearcher()
 $result=$searcher.Search("IsInstalled=0 and IsHidden=0 and Type='Software' and UpdateID='$UpdateID' and RevisionNumber=$Revision")
 if($result.ResultCode -ne 2 -or $result.Updates.Count -ne 1){throw 'Exact approved update is not uniquely available; reassess.'}
 $update=$result.Updates.Item(0)
 if($update.Identity.UpdateID -ne $UpdateID.ToString() -or $update.Identity.RevisionNumber -ne $Revision){throw 'Update identity mismatch.'}
 Record 'Offered' $update.Title
 if($Mode -eq 'Preview'){Record 'Preview' 'No download or installation requested.';return}
 if(!$update.EulaAccepted){throw 'Update license terms must be reviewed and accepted separately.'}
 if($update.InstallationBehavior.CanRequestUserInput){throw 'Interactive update requires manual installation.'}
 if($update.InstallationBehavior.RebootBehavior -eq 1){throw 'Update always requires restart; use separately managed installation.'}
 if((New-Object -ComObject Microsoft.Update.SystemInfo).RebootRequired){throw 'Pending update restart; resolve before installation.'}
 if(!$PSCmdlet.ShouldProcess($env:COMPUTERNAME,('Download and install '+$update.Title+' '+$UpdateID+' revision '+$Revision))){Record 'Skipped' 'Not confirmed';return}
 $collection=New-Object -ComObject Microsoft.Update.UpdateColl
 [void]$collection.Add($update)
 $downloader=$session.CreateUpdateDownloader()
 $downloader.Updates=$collection
 $download=$downloader.Download()
 if($download.ResultCode -ne 2 -or !$update.IsDownloaded){throw 'Download not confirmed successful.'}
 Record 'Downloaded' $update.Title
 $installer=$session.CreateUpdateInstaller()
 $installer.Updates=$collection
 $installer.AllowSourcePrompts=$false
 if($installer.IsBusy -or $installer.RebootRequiredBeforeInstallation){throw 'Installer busy or restart required before installation.'}
 $installed=$installer.Install()
 $individual=$installed.GetUpdateResult(0)
 Record 'Install result' ('Overall='+$installed.ResultCode+'; update='+$individual.ResultCode+'; HRESULT='+$individual.HResult+'; reboot required='+$installed.RebootRequired)
 if($installed.ResultCode -ne 2 -or $individual.ResultCode -ne 2){throw 'Installation not confirmed successful; investigate before retry.'}
 Record 'Command completed' 'Reassess installed updates and restart status. No restart requested by Nehemiah.'
}catch{Record 'Failed' $_.Exception.Message;throw}
finally{Write-Host "Approved update activity log: $log"}
