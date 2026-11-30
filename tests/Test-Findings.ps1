# Cross-platform runtime tests using synthetic evidence only.
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot '../Modules/Findings.ps1')
$run=Join-Path ([IO.Path]::GetTempPath()) ('Nehemiah-test-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $run | Out-Null
$asset=[pscustomobject]@{Windows='Windows 11'}
$errorsFound=@()
$script:passed=0
function Assert-Finding($rows,$category,$status,$detail){
 if(!@($rows | Where-Object {$_.Category -eq $category -and $_.Status -eq $status -and $_.Detail -like $detail}).Count){
  throw "Expected finding: $category / $status / $detail"
 }
 $script:passed++
 Write-Host "PASS $category / $status / $detail"
}
try {
 $rows=@(Get-AuditFindings)
 Assert-Finding $rows 'Storage capacity' 'Unverified' '*'
 Assert-Finding $rows 'Drive health' 'Unverified' '*'
 Assert-Finding $rows 'Firewall' 'Unverified' '*'
 Assert-Finding $rows 'Backup' 'Unverified' '*'
 @(
 [pscustomobject]@{DeviceID='ZERO';Size='1000';FreeSpace='0'}
 [pscustomobject]@{DeviceID='LOW';Size='1000';FreeSpace='100'}
 [pscustomobject]@{DeviceID='OK';Size='1000';FreeSpace='500'}
 [pscustomobject]@{DeviceID='BAD';Size='invalid';FreeSpace='10'}
 [pscustomobject]@{DeviceID='IMPOSSIBLE';Size='1000';FreeSpace='2000'}
 [pscustomobject]@{DeviceID='NEGATIVE';Size='1000';FreeSpace='-1'}
 ) | Export-Csv -LiteralPath (Join-Path $run 'Volumes.csv') -NoTypeInformation
 @([pscustomobject]@{HealthStatus='Unhealthy'}) | Export-Csv -LiteralPath (Join-Path $run 'PhysicalDisks.csv') -NoTypeInformation
 $rows=@(Get-AuditFindings)
 Assert-Finding $rows 'Storage capacity' 'Critical' 'ZERO *'
 Assert-Finding $rows 'Storage capacity' 'Warning' 'LOW *'
 Assert-Finding $rows 'Storage capacity' 'Pass' 'OK *'
 Assert-Finding $rows 'Storage capacity' 'Unverified' 'BAD *'
 Assert-Finding $rows 'Storage capacity' 'Unverified' 'IMPOSSIBLE *'
 Assert-Finding $rows 'Storage capacity' 'Unverified' 'NEGATIVE *'
 Assert-Finding $rows 'Drive health' 'Critical' '*'
 $asset.Windows='Windows 10'
 $errorsFound=@('Synthetic error')
 $rows=@(Get-AuditFindings)
 Assert-Finding $rows 'Operating system' 'Warning' '*'
 Assert-Finding $rows 'Collection' 'Unverified' '*'
 Write-Host "Findings assertions passed: $script:passed"
}finally{
 Remove-Item -LiteralPath $run -Recurse -Force
}
