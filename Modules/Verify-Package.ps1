# Verify the release manifest against local package files. No repairs or downloads.
[CmdletBinding()]
param([string]$Root=(Split-Path $PSScriptRoot -Parent))
$ErrorActionPreference='Stop'
$base=[IO.Path]::GetFullPath($Root)
$manifest=Join-Path $base 'SHA256SUMS.txt'
if(!(Test-Path -LiteralPath $manifest -PathType Leaf)){throw 'Package checksum manifest missing.'}
$seen=@{}
$count=0
foreach($line in Get-Content -LiteralPath $manifest){
 if($line -notmatch '^([0-9a-fA-F]{64})  \./([A-Za-z0-9_ .\-/]+)$'){throw 'Invalid package manifest entry.'}
 $expected=$Matches[1]; $relative=$Matches[2]
 $parts=$relative.Split('/')
 if(@($parts | Where-Object {$_ -in @('','.','..')}).Count){throw 'Unsafe package manifest path.'}
 if($seen.ContainsKey($relative)){throw 'Duplicate package manifest entry.'}
 $seen[$relative]=$true
 $path=$base
 foreach($part in $parts){
  $path=Join-Path $path $part
  $item=Get-Item -LiteralPath $path -Force -ErrorAction Stop
  if($item.Attributes -band [IO.FileAttributes]::ReparsePoint){throw "Reparse point in package path: $relative"}
 }
 if(!(Test-Path -LiteralPath $path -PathType Leaf)){throw "Missing package file: $relative"}
 if((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $expected){throw "Checksum mismatch: $relative"}
 $count++
}
if(!$count){throw 'Empty package manifest.'}
foreach($required in @('Nehemiah.ps1','Nehemiah-GUI.ps1','Launch-Nehemiah.cmd','Modules/Startup-Check.ps1','Modules/Verify-Package.ps1')){
 if(!$seen.ContainsKey($required)){throw "Required manifest entry missing: $required"}
}
Write-Output "Verified $count listed files. A checksum manifest alone does not establish publisher authenticity."
