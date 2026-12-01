# Nehemiah v1.0-RC2 - read-only audit development build
# Created by Cary Ortiz (c) 2026
param([string]$ClientId, [string]$RunToken)
$ErrorActionPreference = 'Stop'
if($env:OS -ne 'Windows_NT'){throw 'Windows required for workstation audit.'}
$root = $PSScriptRoot
$client = $ClientId
if ([string]::IsNullOrWhiteSpace($client)) { $client = Read-Host 'Client ID (Enter for TEST-001)' }
if ([string]::IsNullOrWhiteSpace($client)) { $client = 'TEST-001' }
if ($client -notmatch '^[a-zA-Z0-9][a-zA-Z0-9 _-]{0,60}$') { throw 'Invalid client name' }
$folder = Join-Path $root "Clients\$client"
if (!$RunToken) { $RunToken = [guid]::NewGuid().ToString('N') }
if ($RunToken -notmatch '^[a-fA-F0-9]{32}$') { throw 'Invalid run token' }
$run = Join-Path $folder ("Audit-Baselines\" + $env:COMPUTERNAME + '-' + (Get-Date -Format yyyyMMdd-HHmmss) + '-' + $RunToken)
New-Item -ItemType Directory -Path $run -Force | Out-Null
$errorsFound = New-Object System.Collections.Generic.List[string]
function Collect($name, [scriptblock]$action) {
  Write-Host ('Collecting: '+$name)
  Add-Content -LiteralPath (Join-Path $run 'Progress.txt') -Value ('Collecting: '+$name) -Encoding UTF8
  try { & $action } catch { $errorsFound.Add("$name : $($_.Exception.Message)"); $null }
  finally { Add-Content -LiteralPath (Join-Path $run 'Progress.txt') -Value ('Finished: '+$name) -Encoding UTF8 }
}
function SaveCsv($name, $data) {
  if ($null -ne $data) { $data | Export-Csv (Join-Path $run "$name.csv") -NoTypeInformation -Encoding UTF8 }
}
Write-Host 'NEHEMIAH | Assess. Restore. Protect.' -ForegroundColor Yellow
$pc = Collect 'Computer' { Get-CimInstance Win32_ComputerSystem }
$bios = Collect 'BIOS' { Get-CimInstance Win32_BIOS }
$os = Collect 'OS' { Get-CimInstance Win32_OperatingSystem }
$cpu = Collect 'CPU' { Get-CimInstance Win32_Processor }
$uuid = Collect 'UUID' { (Get-CimInstance Win32_ComputerSystemProduct).UUID }
$asset = [pscustomobject]@{AssetID=$uuid; ComputerName=$env:COMPUTERNAME; Manufacturer=$pc.Manufacturer; Model=$pc.Model; Serial=$bios.SerialNumber; BIOS=$bios.SMBIOSBIOSVersion; Windows=$os.Caption; Version=$os.Version; Build=$os.BuildNumber; RAMGB=$(if($null -ne $pc.TotalPhysicalMemory){[math]::Round($pc.TotalPhysicalMemory/1GB,2)}else{'Unverified'}); CPU=($cpu.Name -join '; '); LastBoot=$os.LastBootUpTime; AuditDate=(Get-Date -Format o)}
SaveCsv 'Workstations' $asset
# Record the effective token and observed membership; do not request elevation.
SaveCsv 'AuditContext' (Collect 'Audit privilege and membership' {
  $identity=[Security.Principal.WindowsIdentity]::GetCurrent()
  try{
    $principal=New-Object Security.Principal.WindowsPrincipal($identity)
    $elevated=$principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    [pscustomobject]@{
      EffectiveAdministrator=$elevated
      DomainJoined=$(if($null -ne $pc -and $null -ne $pc.PartOfDomain){[string]$pc.PartOfDomain}else{'Unverified'})
      DomainOrWorkgroup=$pc.Domain
      PowerShellVersion=$PSVersionTable.PSVersion.ToString()
      Note='Effective token only; does not establish account eligibility or authorization. No elevation requested.'
    }
  }finally{$identity.Dispose()}
})

$apps = Collect 'Software' { Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*','HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' -ErrorAction SilentlyContinue | Where-Object DisplayName | Select-Object @{n='AssetID';e={$uuid}},DisplayName,DisplayVersion,Publisher,InstallDate }
SaveCsv 'Software' $apps
SaveCsv 'Storage' (Collect 'Storage' { Get-CimInstance Win32_DiskDrive | Select-Object @{n='AssetID';e={$uuid}},Model,SerialNumber,Size,FirmwareRevision,Status })
SaveCsv 'Volumes' (Collect 'Volumes' { Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | Select-Object DeviceID,Size,FreeSpace })
SaveCsv 'Memory' (Collect 'Memory' { Get-CimInstance Win32_PhysicalMemory | Select-Object Manufacturer,PartNumber,SerialNumber,Capacity,Speed })
SaveCsv 'Graphics' (Collect 'Graphics' { Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion })
SaveCsv 'Updates' (Collect 'Updates' { Get-HotFix | Select-Object HotFixID,Description,InstalledOn })
SaveCsv 'Startup' (Collect 'Startup' { Get-CimInstance Win32_StartupCommand | Select-Object Name,Command,Location })
SaveCsv 'Firewall' (Collect 'Firewall' { Get-NetFirewallProfile | Select-Object Name,Enabled })
SaveCsv 'Defender' (Collect 'Defender' { Get-MpComputerStatus | Select-Object AntivirusEnabled,RealTimeProtectionEnabled,AntivirusSignatureLastUpdated,QuickScanAge })
SaveCsv 'Events' (Collect 'Events' { Get-WinEvent -FilterHashtable @{LogName='System';Level=1,2;StartTime=(Get-Date).AddDays(-30)} -MaxEvents 200 | Select-Object TimeCreated,Id,ProviderName,LevelDisplayName })
$rd = $apps | Where-Object DisplayName -like 'RustDesk*' | Select-Object -First 1
$svc = Get-Service -Name RustDesk -ErrorAction SilentlyContinue
SaveCsv 'Remote Support' ([pscustomobject]@{AssetID=$uuid;ComputerName=$env:COMPUTERNAME;RustDeskVersion=$rd.DisplayVersion;RustDeskID='Unverified';ServiceStatus=$svc.Status;UnattendedAccess='Unverified';Authorization='Unverified'})
. (Join-Path $root 'Modules/ExtendedAudit.ps1')
Invoke-ExtendedAudit
Add-Content -LiteralPath (Join-Path $run 'Progress.txt') -Value 'Generating findings and reports' -Encoding UTF8
. (Join-Path $root 'Modules/Findings.ps1')
$findings = @(Get-AuditFindings)
SaveCsv 'Findings' $findings
$errorsFound | Set-Content (Join-Path $run 'Audit-errors.txt') -Encoding UTF8
$style='body{font:16px Segoe UI,Arial;background:#101b2a;color:#e5e7eb;padding:32px}h1,h2{color:#d6ad60}table{border-collapse:collapse}td,th{padding:8px;border:1px solid #475569}footer{margin-top:30px;color:#aeb8c5}'
$org = $client
$profilePath = Join-Path $root "Configuration/$client.json"
if(Test-Path $profilePath){ $org = (Get-Content $profilePath -Raw | ConvertFrom-Json).organization }
$head="<h1>NEHEMIAH</h1><p>Assess. Restore. Protect.</p><h2>$([System.Net.WebUtility]::HtmlEncode($org))</h2>"
$foot='<footer>Created by Cary Ortiz &copy; 2026 | Read-only audit v1.0-RC2</footer>'
$tech=$head+'<h2>Technical audit</h2>'+($asset | ConvertTo-Html -Fragment | Out-String)
foreach($f in Get-ChildItem $run -Filter '*.csv') { $tech += '<h2>'+[System.Net.WebUtility]::HtmlEncode($f.BaseName)+'</h2>'+ (Import-Csv $f.FullName | ConvertTo-Html -Fragment | Out-String) }
$tech += '<h2>Collection errors</h2><pre>'+[System.Net.WebUtility]::HtmlEncode(($errorsFound -join "`n"))+'</pre>'
ConvertTo-Html -Title 'Nehemiah Technical Audit' -Head "<style>$style</style>" -Body ($tech+$foot) | Set-Content (Join-Path $run 'Technical.html') -Encoding UTF8
$clientBody=$head+'<h2>Client technology assessment</h2>'+($asset | Select-Object ComputerName,Manufacturer,Model,Windows,RAMGB | ConvertTo-Html -Fragment | Out-String)+'<p>Initial inventory collected. No maintenance or configuration changes performed. Findings below reflect available evidence; unverified items require review.</p>' + ($findings | Select-Object Category,Status,Recommendation | ConvertTo-Html -Fragment | Out-String)
ConvertTo-Html -Title 'Nehemiah Client Assessment' -Head "<style>$style</style>" -Body ($clientBody+$foot) | Set-Content (Join-Path $run 'Client.html') -Encoding UTF8
Set-Content -LiteralPath (Join-Path $run 'AuditComplete.txt') -Value $RunToken -Encoding UTF8
Write-Host "Audit files saved to $run" -ForegroundColor Green
