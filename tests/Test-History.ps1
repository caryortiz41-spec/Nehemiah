# Synthetic maintenance evidence tests, no Windows changes.
$ErrorActionPreference='Stop'
$dir=Join-Path ([IO.Path]::GetTempPath()) ('Nehemiah-history-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $dir | Out-Null
$script:passed=0
function Assert-Check([bool]$condition,[string]$name){
 if(!$condition){throw "FAIL $name"}
 $script:passed++; Write-Host "PASS $name"
}
try {
 $module=Join-Path $PSScriptRoot '../Modules/History.ps1'
 & $module -LogDirectory $dir
 Assert-Check (@(Get-ChildItem $dir -Filter 'History-summary-*').Count -eq 0) 'Empty history produces no misleading summary'
 @(
 [pscustomobject]@{Timestamp='2026-11-30T12:00:00Z';Computer='TEST';Task='RestorePoint';Mode='Apply';State='Failed';Detail='Synthetic failure'}
 [pscustomobject]@{Timestamp='2026-11-30T13:00:00Z';Computer='TEST';Task='TempCleanup';Mode='Preview';State='Preview';Detail='No changes'}
 ) | Export-Csv (Join-Path $dir 'Restore-test.csv') -NoTypeInformation
 [pscustomobject]@{Timestamp='2026-11-30T14:00:00Z';Computer='TEST';Area='Recovery readiness';State='Unverified';Detail='Not tested'} | Export-Csv (Join-Path $dir 'Backup-test.csv') -NoTypeInformation
 [pscustomobject]@{Timestamp='2026-11-30T15:00:00Z';Computer='TEST';Area='Unrelated';State='Pass';Detail='Ignore'} | Export-Csv (Join-Path $dir 'Unrelated.csv') -NoTypeInformation
 & $module -LogDirectory $dir
 $summary=Get-ChildItem $dir -Filter 'History-summary-*' | Select-Object -First 1
 $rows=@(Import-Csv $summary.FullName)
 Assert-Check ($rows.Count -eq 3) 'Only recognized source evidence included'
 Assert-Check ($rows[0].State -eq 'Unverified') 'Recovery uncertainty retained'
 Assert-Check ($rows[-1].State -eq 'Failed') 'Failure retained'
 Assert-Check ($rows[-1].Evidence -eq 'Restore-test.csv') 'Source filename retained'
 Assert-Check ($rows[1].Mode -eq 'Preview') 'Preview distinguished from execution'
 & $module -LogDirectory $dir
 foreach($file in Get-ChildItem $dir -Filter 'History-summary-*'){
  Assert-Check (@(Import-Csv $file.FullName).Count -eq 3) 'Prior summaries not recursively imported'
 }
 Write-Host "History assertions passed: $script:passed"
}finally{Remove-Item -LiteralPath $dir -Recurse -Force}
