$ErrorActionPreference='Stop'
$dir=Join-Path ([IO.Path]::GetTempPath()) ('Nehemiah-package-'+[guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path (Join-Path $dir 'Modules') -Force | Out-Null
try{
 $names=@('Nehemiah.ps1','Nehemiah-GUI.ps1','Launch-Nehemiah.cmd','Modules/Startup-Check.ps1','Modules/Verify-Package.ps1')
 $lines=@(foreach($name in $names){
  $file=Join-Path $dir $name
  Set-Content -LiteralPath $file -Value 'Synthetic test fixture'
  ((Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLower()+'  ./'+$name)
 })
 $manifest=Join-Path $dir 'SHA256SUMS.txt'
 Set-Content -LiteralPath $manifest -Value $lines
 $verify=Join-Path $PSScriptRoot '../Modules/Verify-Package.ps1'
 & $verify -Root $dir
 Write-Host 'PASS valid manifest'
 Set-Content -LiteralPath (Join-Path $dir 'Nehemiah.ps1') -Value 'Modified test fixture'
 $failed=$false
 try{& $verify -Root $dir}catch{if($_.Exception.Message -like 'Checksum mismatch*'){$failed=$true}else{throw}}
 if(!$failed){throw 'Modified file accepted.'}
 Write-Host 'PASS modified file rejected'
 Set-Content -LiteralPath $manifest -Value ($lines[0].Substring(0,64)+'  ./../outside')
 $failed=$false
 try{& $verify -Root $dir}catch{if($_.Exception.Message -like 'Unsafe package manifest path*'){$failed=$true}else{throw}}
 if(!$failed){throw 'Unsafe path accepted.'}
 Write-Host 'PASS unsafe path rejected'
 Write-Host 'Package assertions passed: 3'
}finally{Remove-Item -LiteralPath $dir -Recurse -Force}
