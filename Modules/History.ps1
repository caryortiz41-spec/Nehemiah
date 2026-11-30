# Read-only consolidation of maintenance CSV evidence for the selected client.
[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$LogDirectory)
$ErrorActionPreference='Stop'
if(!(Test-Path -LiteralPath $LogDirectory -PathType Container)){throw 'Maintenance history not found.'}
$rows=New-Object System.Collections.Generic.List[object]
foreach($file in (Get-ChildItem -LiteralPath $LogDirectory -File -Filter '*.csv')){
 if($file.Name -notmatch '^(Restore|Protect|ApprovedUpdate|ApplicationUpgrade|Updates|Backup)-'){continue}
 try{
  foreach($entry in (Import-Csv -LiteralPath $file.FullName -ErrorAction Stop)){
   $area=if($entry.Task){$entry.Task}elseif($entry.Area){$entry.Area}elseif($entry.Source){$entry.Source}else{$entry.PackageID}
   $rows.Add([pscustomobject]@{Timestamp=$entry.Timestamp;Computer=$entry.Computer;Area=$area;Mode=$entry.Mode;State=$entry.State;Detail=$entry.Detail;Evidence=$file.Name})
  }
 }catch{
  $rows.Add([pscustomobject]@{Timestamp='';Computer='';Area='History';Mode='Review';State='Unverified';Detail=$_.Exception.Message;Evidence=$file.Name})
 }
}
if(!$rows.Count){Write-Host 'No recognized maintenance records found.';return}
$out=Join-Path $LogDirectory ('History-summary-'+[guid]::NewGuid().ToString('N')+'.csv')
$rows | Sort-Object Timestamp -Descending | Export-Csv -LiteralPath $out -NoTypeInformation -Encoding UTF8
Write-Host "Consolidated maintenance evidence: $out"
Write-Host 'Command completion is not proof of repair or absence of malware. Review original evidence.'
