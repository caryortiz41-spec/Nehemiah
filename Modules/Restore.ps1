# Nehemiah Restore v0.9.7. Preview by default; Windows PowerShell 5.1.
[CmdletBinding(SupportsShouldProcess=$true,ConfirmImpact='High')]
param(
    [ValidateSet('Preview','Apply')][string]$Mode='Preview',
    [ValidateSet('RestorePoint','TempCleanup','IntegrityScan','DriveAnalysis','IntegrityRepair','DriveOptimize')][string[]]$Task=@('TempCleanup'),
    [string]$TaskList,
    [string]$ApprovalReference,
    [string]$RecoveryVerification,
    [string]$LogDirectory=(Join-Path $PSScriptRoot '../Logs')
)
$ErrorActionPreference='Stop'
if($PSBoundParameters.ContainsKey('TaskList')){
    if($PSBoundParameters.ContainsKey('Task')){throw 'Specify Task or TaskList, not both.'}
    $requested=@($TaskList -split ',')
    if(!$requested.Count -or @($requested | Where-Object {$_ -notin @('RestorePoint','TempCleanup','IntegrityScan','DriveAnalysis','IntegrityRepair','DriveOptimize')}).Count){throw 'Invalid maintenance task list.'}
    $Task=$requested
}
if($env:OS -ne 'Windows_NT'){throw 'Windows required.'}
if($Mode -eq 'Apply' -and [string]::IsNullOrWhiteSpace($ApprovalReference)){throw 'Document client approval before applying maintenance.'}
$admin=([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if($Mode -eq 'Apply' -and !$admin){throw 'Administrator session required.'}
if($Mode -eq 'Apply' -and @($Task | Where-Object {$_ -in @('IntegrityRepair','DriveOptimize')}).Count -and [string]::IsNullOrWhiteSpace($RecoveryVerification)){
    throw 'Record verified backup and recovery readiness before advanced maintenance.'
}
New-Item -ItemType Directory -Path $LogDirectory -Force | Out-Null
$log=Join-Path $LogDirectory ("Restore-"+$env:COMPUTERNAME+"-"+[guid]::NewGuid().ToString()+".csv")
function Record($name,$state,$detail){
    [pscustomobject]@{Timestamp=(Get-Date -Format o);Computer=$env:COMPUTERNAME;Task=$name;Mode=$Mode;State=$state;Detail=$detail;Approval=$ApprovalReference;RecoveryVerification=$RecoveryVerification} |
        Export-Csv -LiteralPath $log -Append -NoTypeInformation -Encoding UTF8
}
function NativeCheck($file,[string[]]$arguments){
    $output=& $file @arguments 2>&1
    $code=$LASTEXITCODE
    Record $current 'Diagnostic output' ($output -join ' ')
    if($code -ne 0){throw "$file returned exit code $code; review diagnostic output."}
}
# Conservative cleanup: only ordinary files directly in the current user's
# conventional temp directory, older than 14 days. Never traverse directories.
function Get-TempCandidates {
    $base=Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Temp'
    $dir=Get-Item -LiteralPath $base -Force
    if(!$dir.PSIsContainer -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Unexpected temporary directory.'}
    $parent=$dir
    while($null -ne $parent){
        if($parent.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Reparse point in temporary directory ancestry.'}
        $parent=$parent.Parent
    }
    Get-ChildItem -LiteralPath $dir.FullName -File -Force | Where-Object {
        $_.LastWriteTime -lt (Get-Date).AddDays(-14) -and
        !($_.Attributes -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::ReadOnly -bor [IO.FileAttributes]::System -bor [IO.FileAttributes]::Hidden))
    }
}
function Assert-HealthySystemStorage {
    $letter=$env:SystemDrive.TrimEnd(':')
    $partition=Get-Partition -DriveLetter $letter -ErrorAction Stop
    $disk=Get-Disk -Number $partition.DiskNumber -ErrorAction Stop
    $volume=Get-Volume -DriveLetter $letter -ErrorAction Stop
    if($disk.HealthStatus -ne 'Healthy' -or $volume.HealthStatus -ne 'Healthy'){
        throw 'System storage health not confirmed; verify backup and investigate before proceeding.'
    }
}
foreach($current in ($Task | Select-Object -Unique)){
    try{
        switch($current){
            'TempCleanup' {
                $files=@(Get-TempCandidates)
                $bytes=($files | Measure-Object Length -Sum).Sum
                Record $current 'Preview' ("Candidates: "+$files.Count+"; bytes: "+$bytes)
                if($Mode -eq 'Apply' -and $files.Count -gt 0 -and $PSCmdlet.ShouldProcess('Current user temp files older than 14 days','Remove selected ordinary files')){
                    $removed=0
                    foreach($f in $files){
                        try{
                            $fresh=Get-Item -LiteralPath $f.FullName -Force
                            if($fresh.PSIsContainer -or $fresh.LastWriteTime -ge (Get-Date).AddDays(-14) -or ($fresh.Attributes -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::ReadOnly -bor [IO.FileAttributes]::System -bor [IO.FileAttributes]::Hidden))){continue}
                            Remove-Item -LiteralPath $fresh.FullName -Confirm:$false -ErrorAction Stop
                            $removed++
                        }catch{Record $current 'Skipped' $_.Exception.Message}
                    }
                    Record $current 'Completed' "Files removed: $removed"
                }
            }
            'RestorePoint' {
                Record $current 'Preview' 'Request a restore point; does not enable System Protection or override frequency limits.'
                if($Mode -eq 'Apply' -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME,'Create restore point')){
                    $description='Nehemiah-'+[guid]::NewGuid().ToString()
                    Checkpoint-Computer -Description $description -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
                    if(!(Get-ComputerRestorePoint | Where-Object Description -eq $description)){throw 'Restore point not verified.'}
                    Record $current 'Completed' 'New restore point verified.'
                }
            }
            'IntegrityScan' {
                Record $current 'Preview' 'DISM ScanHealth and SFC verifyonly; no repair requested.'
                if($Mode -eq 'Apply' -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME,'Run integrity diagnostics')){
                    NativeCheck 'dism.exe' @('/Online','/Cleanup-Image','/ScanHealth')
                    NativeCheck 'sfc.exe' @('/verifyonly')
                    Record $current 'Completed' 'Diagnostics returned success; review output for findings.'
                }
            }
            'IntegrityRepair' {
                Record $current 'Preview' 'DISM RestoreHealth followed by SFC scannow; may require Windows Update access and a later restart. Verified recovery required.'
                if($Mode -eq 'Apply' -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME,'Repair Windows component store and system files')){
                    Assert-HealthySystemStorage
                    NativeCheck 'dism.exe' @('/Online','/Cleanup-Image','/RestoreHealth','/NoRestart')
                    NativeCheck 'sfc.exe' @('/scannow')
                    Record $current 'Command completed' 'Review DISM and SFC output and pending restart status; re-audit to verify repair.'
                }
            }
            'DriveOptimize' {
                Record $current 'Preview' 'Windows media-aware optimization of system volume only; verified recovery and healthy storage required.'
                if($Mode -eq 'Apply' -and $PSCmdlet.ShouldProcess($env:SystemDrive,'Optimize system volume using Windows media-aware method')){
                    Assert-HealthySystemStorage
                    NativeCheck 'defrag.exe' @($env:SystemDrive,'/O','/U','/V')
                    Record $current 'Command completed' 'Optimization command finished; review output.'
                }
            }
            'DriveAnalysis' {
                Record $current 'Preview' 'Analyze the system volume only; no defragmentation or repair.'
                if($Mode -eq 'Apply' -and $PSCmdlet.ShouldProcess($env:SystemDrive,'Analyze volume')){
                    NativeCheck 'defrag.exe' @($env:SystemDrive,'/A','/V')
                    Record $current 'Completed' 'Analysis finished; review output.'
                }
            }
        }
    }catch{Record $current 'Failed' $_.Exception.Message; Write-Warning "$current failed; see log."}
}
Write-Host "Maintenance log: $log"
