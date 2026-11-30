# Record manually verified, authorized remote support; never configure remote access.
[CmdletBinding()]
param(
 [Parameter(Mandatory=$true)][ValidatePattern('^[a-zA-Z0-9][a-zA-Z0-9 _-]{0,60}$')][string]$ClientId,
 [Parameter(Mandatory=$true)][ValidateSet('Authorized','Revoked')][string]$Authorization,
 [Parameter(Mandatory=$true)][ValidatePattern('^[A-Za-z0-9._-]{1,80}$')][string]$ApprovalReference,
 [ValidatePattern('^[0-9]{6,16}$')][string]$RustDeskID,
 [ValidateSet('Unverified','Disabled','Enabled')][string]$UnattendedAccess='Unverified',
 [ValidateSet('Not tested','Passed','Failed')][string]$ConnectionTest='Not tested'
)
$ErrorActionPreference='Stop'
if($env:OS -ne 'Windows_NT'){throw 'Windows required.'}
$asset=[guid](Get-CimInstance Win32_ComputerSystemProduct -ErrorAction Stop).UUID
if($asset -eq [guid]::Empty -or $asset.ToString() -eq 'ffffffff-ffff-ffff-ffff-ffffffffffff'){throw 'Verified asset UUID required.'}
if($Authorization -eq 'Authorized' -and !$RustDeskID){throw 'Manually verified displayed ID required.'}
if($Authorization -eq 'Revoked'){$RustDeskID='';$UnattendedAccess='Unverified';$ConnectionTest='Not tested'}
$root=Join-Path $PSScriptRoot ('../Clients/'+$ClientId+'/Remote-Enrollment')
New-Item -ItemType Directory -Path $root -Force | Out-Null
$now=[datetime]::UtcNow.ToString('o')
$row=[pscustomobject]@{AssetID=$asset.ToString();ComputerName=$env:COMPUTERNAME;RecordedAt=$now;RustDeskID=$RustDeskID;Authorization=$Authorization;ApprovalReference=$ApprovalReference;UnattendedAccess=$UnattendedAccess;ConnectionTest=$ConnectionTest;Evidence='Operator attestation'}
$file=Join-Path $root ([guid]::NewGuid().ToString('N')+'.csv')
$row | Export-Csv -LiteralPath $file -NoTypeInformation -Encoding UTF8
Write-Host "Enrollment record: $file"
Write-Host 'Record only. No remote settings were changed. Revocation must be performed separately in RustDesk.'
