# Classify collected evidence without making system changes.
function Get-AuditFindings {
    $findings = New-Object System.Collections.Generic.List[object]
    function Add-Finding($category,$status,$detail,$action) {
        $findings.Add([pscustomobject]@{Category=$category;Status=$status;Detail=$detail;Recommendation=$action})
    }
    function Read-Evidence($name) {
        $path = Join-Path $run "$name.csv"
        if(Test-Path $path){ Import-Csv $path }
    }
    $volumes = @(Read-Evidence 'Volumes')
    if(!$volumes.Count){ Add-Finding 'Storage capacity' 'Unverified' 'Capacity unavailable.' 'Inspect local storage.' }
    foreach($v in $volumes){
        $size=0.0; $free=0.0
        if(![double]::TryParse($v.Size,[ref]$size) -or ![double]::TryParse($v.FreeSpace,[ref]$free) -or $size -le 0 -or $free -lt 0 -or $free -gt $size){ Add-Finding 'Storage capacity' 'Unverified' "$($v.DeviceID) capacity unavailable." 'Inspect volume.'; continue }
        $pct = [math]::Round(100*$free/$size,1)
        $status = if($pct -lt 5){'Critical'}elseif($pct -lt 15){'Warning'}else{'Pass'}
        Add-Finding 'Storage capacity' $status "$($v.DeviceID) has $pct percent free." 'Review storage usage; preserve user data.'
    }
    $fw = @(Read-Evidence 'Firewall')
    if($fw.Count -ne 3){ Add-Finding 'Firewall' 'Unverified' 'Not all profiles were collected.' 'Review firewall settings.' }
    elseif(@($fw | Where-Object Enabled -ne 'True').Count){ Add-Finding 'Firewall' 'Warning' 'At least one firewall profile is disabled.' 'Review policy and approved exceptions.' }
    else { Add-Finding 'Firewall' 'Pass' 'All three profiles enabled.' 'Maintain current configuration.' }
    $def = @(Read-Evidence 'Defender')
    if(!$def.Count -or $def[0].RealTimeProtectionEnabled -ne 'True'){ Add-Finding 'Antivirus' 'Unverified' 'Defender real-time protection not confirmed; another provider may be installed.' 'Verify active antivirus and signature freshness.' }
    else { Add-Finding 'Antivirus' 'Informational' 'Defender real-time protection reported active.' 'Verify signature freshness and scan history.' }
    $disks=@(Read-Evidence 'PhysicalDisks')
    if(!$disks.Count){Add-Finding 'Drive health' 'Unverified' 'No physical disk health evidence collected.' 'Inspect storage health.'}
    foreach($d in $disks){
        if($d.HealthStatus -eq 'Healthy'){ Add-Finding 'Drive health' 'Pass' 'Drive reports healthy.' 'Continue monitoring.' }
        elseif($d.HealthStatus -in @('Warning','Unhealthy')){ Add-Finding 'Drive health' 'Critical' 'A drive reports degraded health.' 'Verify backup before repair or intensive testing.' }
        else { Add-Finding 'Drive health' 'Unverified' 'Drive health not confirmed.' 'Inspect manufacturer diagnostics.' }
    }
    if($asset.Windows -match 'Windows 10'){ Add-Finding 'Operating system' 'Warning' 'Windows 10 detected; support depends on edition and ESU coverage.' 'Verify lifecycle and ESU or plan upgrade.' }
    else { Add-Finding 'Operating system' 'Unverified' 'Support lifecycle not automatically verified.' 'Check edition, release and Microsoft lifecycle.' }
    Add-Finding 'Updates' 'Unverified' 'Installed hotfix list is not proof of patch compliance.' 'Check pending and missing updates.'
    Add-Finding 'Backup' 'Unverified' 'No successful backup or restoration verified.' 'Verify backup and perform test restore.'
    Add-Finding 'Physical inspection' 'Unverified' 'Physical condition not inspected by software.' 'Inspect ventilation, cables and peripherals.'
    Add-Finding 'Client applications' 'Unverified' 'Business application functionality not tested.' 'Confirm critical application and peripheral operation with staff.'
    Add-Finding 'System integrity' 'Unverified' 'Repair and integrity scans not performed.' 'Schedule approved diagnostics when appropriate.'
    Add-Finding 'Remote support' 'Unverified' 'Unattended access and connection not verified.' 'Confirm authorization and test remote support.'
    $context=@(Read-Evidence 'AuditContext')
    if($context.Count -ne 1 -or $context[0].EffectiveAdministrator -notin @('True','False')){
        Add-Finding 'Audit permissions' 'Unverified' 'Effective administrator privileges could not be determined.' 'Confirm permissions with the authorized administrator.'
    }elseif($context[0].EffectiveAdministrator -eq 'False'){
        Add-Finding 'Audit permissions' 'Informational' 'Audit ran without an effective administrator token; some diagnostics may be restricted.' 'Review collection errors; repeat only if authorized.'
    }else{
        Add-Finding 'Audit permissions' 'Informational' 'Audit ran with an effective administrator token.' 'Confirm authorization separately; privileges do not establish consent.'
    }
    foreach($err in $errorsFound){ Add-Finding 'Collection' 'Unverified' 'A diagnostic could not be completed.' 'See technical report for details.' }
    $findings.ToArray()
}
