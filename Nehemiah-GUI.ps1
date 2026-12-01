# Nehemiah v1.0-RC2 Command Center -- Windows PowerShell 5.1
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
$root=$PSScriptRoot
$ErrorActionPreference='Stop'
& (Join-Path $root 'Modules/Startup-Check.ps1') | Out-Null
$navy=[Drawing.Color]::FromArgb(16,27,42)
$panelColor=[Drawing.Color]::FromArgb(24,39,57)
$gold=[Drawing.Color]::FromArgb(214,173,96)
$white=[Drawing.Color]::FromArgb(235,239,245)
$form=New-Object Windows.Forms.Form
$form.Text='NEHEMIAH | Workstation Management Suite'
$form.ClientSize=New-Object Drawing.Size(960,680)
$form.MinimumSize=$form.Size
$form.AutoScaleMode='Dpi'
$form.AutoScroll=$true
$form.StartPosition='CenterScreen'
$form.BackColor=$navy
$form.ForeColor=$white
$form.Font=New-Object Drawing.Font('Segoe UI',11)
$iconPath=Join-Path $root 'Branding/Nehemiah.ico'
if(Test-Path -LiteralPath $iconPath){$form.Icon=New-Object Drawing.Icon($iconPath)}
function LabelAt($parent,$text,$x,$y,$w,$h,$size,$color){
 $l=New-Object Windows.Forms.Label
 $l.Text=$text; $l.SetBounds($x,$y,$w,$h)
 $l.Font=New-Object Drawing.Font('Segoe UI',$size)
 $l.ForeColor=$color; $parent.Controls.Add($l); $l
}
function ButtonAt($parent,$text,$x,$y,$w,$h){
 $b=New-Object Windows.Forms.Button
 $b.Text=$text; $b.SetBounds($x,$y,$w,$h)
 $b.FlatStyle='Flat'; $b.BackColor=$panelColor; $b.ForeColor=$gold
 $parent.Controls.Add($b); $b
}
$logoPath=Join-Path $root 'Branding/Logo.png'
if(Test-Path -LiteralPath $logoPath){
 $logo=New-Object Windows.Forms.PictureBox
 $logo.SetBounds(18,12,72,72); $logo.SizeMode='Zoom'
 $logo.Image=[Drawing.Image]::FromFile($logoPath); $form.Controls.Add($logo)
}
$null=LabelAt $form 'NEHEMIAH' 105 10 600 47 28 $gold
$null=LabelAt $form 'Assess. Restore. Protect.' 108 58 560 26 12 $gold
$null=LabelAt $form 'PILOT | v1.0-RC2' 770 25 180 30 10 $white
$null=LabelAt $form 'Client ID' 20 101 150 24 10 $white
$client=New-Object Windows.Forms.TextBox
$client.SetBounds(20,129,180,28); $client.Text='TEST-001'
$form.Controls.Add($client)
$content=New-Object Windows.Forms.Panel
$content.SetBounds(220,100,720,505); $content.BackColor=$panelColor
$content.AutoScroll=$true
$content.Anchor='Top, Bottom, Left, Right'; $form.Controls.Add($content)
$status=LabelAt $form 'Pilot build - Windows validation required.' 20 620 900 25 10 $white
$status.Anchor='Bottom, Left, Right'
$status.AutoEllipsis=$true
$creditLabel=LabelAt $form 'Created by Cary Ortiz (c) 2026' 660 649 285 24 9 $gold
$creditLabel.Anchor='Bottom, Right'
function ValidClient { $client.Text -match '^[a-zA-Z0-9][a-zA-Z0-9 _-]{0,60}$' }
function OpenRecords($sub){
 if(!(ValidClient)){$status.Text='Invalid client ID.';return}
 $path=Join-Path $root ('Clients/'+$client.Text+'/'+$sub)
 if(Test-Path -LiteralPath $path){Start-Process explorer.exe -ArgumentList ('"'+$path+'"')}
 else{$status.Text='No records found. Collect an audit or process the records on administrator workstation first.'}
}
function LaunchReview($module,$arguments){
 if(!(ValidClient)){$status.Text='Invalid client ID.';return}
 try{
  $path=Join-Path $root ('Modules/'+$module)
  $logs=Join-Path $root ('Clients/'+$client.Text+'/Maintenance-History')
  $line='-NoProfile -NoExit -File "'+$path+'" '+$arguments+' "'+$logs+'"'
  Start-Process powershell.exe -ArgumentList $line -ErrorAction Stop
  $status.Text='Review launched. No corrective actions requested.'
 }catch{$status.Text='Launch failed: '+$_.Exception.Message}
}
$script:auditProcess=$null
$script:auditToken=$null
$script:auditClient=$null
$timer=New-Object Windows.Forms.Timer
$timer.Interval=1000
$script:auditSteps=0
$script:auditState='Idle'
$script:progressBar=$null
$script:progressLabel=$null
function UpdateAuditDisplay {
 if($script:progressBar -and !$script:progressBar.IsDisposed){
  if($script:auditState -eq 'Running'){$script:progressBar.Style='Marquee'}
  else{
   $script:progressBar.Style='Continuous'
   $script:progressBar.Value=if($script:auditState -eq 'Complete'){100}else{0}
  }
 }
 if($script:progressLabel -and !$script:progressLabel.IsDisposed){
  $script:progressLabel.Text=$script:auditState+' | '+$script:auditSteps+' diagnostic attempts finished (may include errors)'
 }
}
function LatestCompletedAudit {
 if(!(ValidClient)){return}
 $base=Join-Path $root ('Clients/'+$client.Text+'/Audit-Baselines')
 if(!(Test-Path -LiteralPath $base)){return}
 foreach($dir in (Get-ChildItem -LiteralPath $base -Directory | Sort-Object Name -Descending)){
  if($dir.Name -notmatch '-([0-9a-fA-F]{32})$'){continue}
  $token=$Matches[1]
  $marker=Join-Path $dir.FullName 'AuditComplete.txt'
  if(!(Test-Path -LiteralPath $marker -PathType Leaf)){continue}
  try{if((Get-Content -LiteralPath $marker -Raw -ErrorAction Stop).Trim() -ne $token){continue}}catch{continue}
  $assetPath=Join-Path $dir.FullName 'Workstations.csv'
  if(Test-Path -LiteralPath $assetPath){
   $asset=Import-Csv -LiteralPath $assetPath
   if($asset.ComputerName -eq $env:COMPUTERNAME){return $dir}
  }
 }
}
function OpenAuditReport([string]$edition){
 if($edition -notin @('Client','Technical')){return}
 $latest=LatestCompletedAudit
 if(!$latest){$status.Text='No completed audit for this workstation and client.';return}
 $report=Join-Path $latest.FullName ($edition+'.html')
 if(!(Test-Path -LiteralPath $report -PathType Leaf)){$status.Text='Requested report is unavailable.';return}
 try{Start-Process -FilePath $report -ErrorAction Stop}
 catch{$status.Text='Report could not open: '+$_.Exception.Message}
}
function ShowInventoryGrid($kind,$grid){
 $grid.Columns.Clear()
 $grid.Rows.Clear()
 if($kind -notin @('Workstations','Software','Storage','Volumes','Memory','Graphics','Findings','Drivers','Updates','AuditContext','Remote Support')){return}
 $latest=LatestCompletedAudit
 if(!$latest){$status.Text='No completed audit for this workstation and client.';return}
 $path=Join-Path $latest.FullName ($kind+'.csv')
 if(!(Test-Path -LiteralPath $path -PathType Leaf)){$status.Text='No collected records for '+$kind;return}
 try{
  $rows=@(Import-Csv -LiteralPath $path -ErrorAction Stop)
  if(!$rows.Count){$status.Text='No records in '+$kind;return}
  $columns=@($rows[0].PSObject.Properties.Name)
  foreach($column in $columns){[void]$grid.Columns.Add($column,$column)}
  foreach($row in ($rows | Select-Object -First 2000)){
   $values=@(foreach($column in $columns){[string]$row.PSObject.Properties[$column].Value})
   [void]$grid.Rows.Add([object[]]$values)
  }
  $status.Text='Showing '+$grid.Rows.Count+' of '+$rows.Count+' records | '+$latest.Name
 }catch{$status.Text='Inventory could not load: '+$_.Exception.Message}
}
function ShowEnrollmentForm {
 if(!(ValidClient)){$status.Text='Invalid client ID.';return}
 $dialog=New-Object Windows.Forms.Form
 $dialog.Text='Record remote support evidence'
 $dialog.ClientSize=New-Object Drawing.Size(570,445)
 $dialog.StartPosition='CenterParent'; $dialog.BackColor=$navy
 $dialog.ForeColor=$white; $dialog.Font=$form.Font
 $null=LabelAt $dialog ('Client: '+$client.Text+' | '+$env:COMPUTERNAME) 20 15 530 32 13 $gold
 $fields=@{}
 $definitions=@(
  @('RustDeskID','Displayed numeric ID',@()),
  @('ApprovalReference','Approval reference (not a password)',@()),
  @('Authorization','Authorization',@('Authorized','Revoked')),
  @('UnattendedAccess','Observed unattended access',@('Unverified','Disabled','Enabled')),
  @('ConnectionTest','Observed connection test',@('Not tested','Passed','Failed'))
 )
 $y=55
 foreach($definition in $definitions){
  $null=LabelAt $dialog $definition[1] 20 $y 275 28 10 $white
  if($definition[2].Count){
   $field=New-Object Windows.Forms.ComboBox
   $field.DropDownStyle='DropDownList'
   $field.Items.AddRange([object[]]$definition[2]); $field.SelectedIndex=0
  }else{$field=New-Object Windows.Forms.TextBox}
  $field.SetBounds(300,$y,245,28); $dialog.Controls.Add($field)
  $fields[$definition[0]]=$field; $y+=48
 }
 $attest=New-Object Windows.Forms.CheckBox
 $attest.Text='I verified the displayed information and client authorization.'
 $attest.SetBounds(20,305,530,44); $dialog.Controls.Add($attest)
 $save=ButtonAt $dialog 'Save enrollment evidence' 20 360 250 45
 $save.DialogResult=[Windows.Forms.DialogResult]::OK
 $dialog.AcceptButton=$save
 try{
  if($dialog.ShowDialog($form) -ne [Windows.Forms.DialogResult]::OK){return}
  if(!$attest.Checked){$status.Text='Enrollment not saved: verification required.';return}
  $params=@{ClientId=$client.Text;Authorization=$fields['Authorization'].Text;ApprovalReference=$fields['ApprovalReference'].Text;UnattendedAccess=$fields['UnattendedAccess'].Text;ConnectionTest=$fields['ConnectionTest'].Text}
  if($params.Authorization -eq 'Authorized'){$params.RustDeskID=$fields['RustDeskID'].Text}
  & (Join-Path $root 'Modules/Connect-Record.ps1') @params -ErrorAction Stop
  $status.Text='Enrollment evidence saved. No remote access settings changed.'
 }catch{$status.Text='Enrollment not saved: '+$_.Exception.Message}
 finally{$dialog.Dispose()}
}
function RunAudit{
 if(!(ValidClient)){$status.Text='Invalid client ID.';return}
 if($script:auditProcess -and !$script:auditProcess.HasExited){$status.Text='An audit is already running.';return}
 try{
  $path=Join-Path $root 'Nehemiah.ps1'
  $script:auditToken=[guid]::NewGuid().ToString('N')
  $script:auditClient=$client.Text
  $line='-NoProfile -File "'+$path+'" -ClientId "'+$script:auditClient+'" -RunToken '+$script:auditToken
  $script:auditProcess=Start-Process powershell.exe -ArgumentList $line -PassThru -ErrorAction Stop
  $script:auditSteps=0; $script:auditState='Running'; UpdateAuditDisplay
  $status.Text='Audit started. Waiting for first diagnostic.'
  $timer.Start()
 }catch{$status.Text='Audit launch failed: '+$_.Exception.Message}
}
$timer.Add_Tick({
 try{
  $base=Join-Path $root ('Clients/'+$script:auditClient+'/Audit-Baselines')
  $dir=$null
  if(Test-Path -LiteralPath $base){
   $dir=Get-ChildItem -LiteralPath $base -Directory | Where-Object Name -like ('*-'+$script:auditToken) | Select-Object -First 1
  }
  if($dir){
   $progressPath=Join-Path $dir.FullName 'Progress.txt'
   if(Test-Path -LiteralPath $progressPath){
    $lines=@(Get-Content -LiteralPath $progressPath -ErrorAction Stop)
    $script:auditSteps=@($lines | Where-Object {$_ -like 'Finished: *'}).Count
    if($lines.Count){$status.Text=[string]$lines[-1]}
   }
  }
  if($script:auditProcess.HasExited){
   $markerValid=$false
   if($dir){
    $marker=Join-Path $dir.FullName 'AuditComplete.txt'
    if(Test-Path -LiteralPath $marker -PathType Leaf){$markerValid=((Get-Content -LiteralPath $marker -Raw).Trim() -eq $script:auditToken)}
   }
   $timer.Stop()
   if($markerValid -and $script:auditProcess.ExitCode -eq 0){
    $script:auditState='Complete'
    $status.Text='Audit complete. Open Dashboard to review collected findings.'
   }else{$script:auditState='Incomplete'; $status.Text='Audit incomplete or failed. Review the audit folder and console errors.'}
  }
 }catch{$status.Text='Progress unavailable: '+$_.Exception.Message; if($script:auditProcess.HasExited){$timer.Stop();$script:auditState='Incomplete'}}
 UpdateAuditDisplay
})
$pages=[ordered]@{
 'Dashboard'=@('Command Center','Select a module to assess this workstation or review collected client records. No sample health scores are shown.')
 'Assess'=@('Read-only assessment','Collect hardware, software, configuration and diagnostic evidence. No maintenance changes are requested.')
 'Inventory'=@('Asset inventory','Open collected records. The consolidated Excel workbook is generated on administrator workstation.')
 'Reports'=@('Technical and client reports','Open baseline reports or processed reports. Keep technical reports restricted.')
 'Restore'=@('Preventive maintenance','Preview maintenance only. No files are deleted by this launcher.')
 'Protect'=@('Security review','Review firewall, Defender and UAC evidence without changing security settings.')
 'Connect'=@('Remote support','Review the authorized enrollment guide. This launcher does not install remote access software.')
 'Watch'=@('Maintenance scheduling','Generate a proposed schedule and inspect existing Nehemiah task status. No tasks are registered by this launcher.')
 'Compare'=@('Before and after','Comparison reports are generated from matching workstation audits on administrator workstation.')
}
function ShowPage($name){
 $script:activePage=$name
 foreach($key in $script:navButtons.Keys){
  $script:navButtons[$key].BackColor=if($key -eq $name){$gold}else{$panelColor}
  $script:navButtons[$key].ForeColor=if($key -eq $name){$navy}else{$gold}
 }
 foreach($control in @($content.Controls)){$control.Dispose()}
 $content.Controls.Clear()
 $entry=$pages[$name]
 $null=LabelAt $content $entry[0] 24 22 650 48 23 $gold
 $null=LabelAt $content $entry[1] 26 84 640 100 12 $white
 switch($name){
  'Dashboard' {
   $null=LabelAt $content ('Workstation: '+$env:COMPUTERNAME) 26 200 640 36 14 $gold
   $latest=LatestCompletedAudit
   $summary='No completed audit found for this workstation.'
   if($latest){
    $findingsPath=Join-Path $latest.FullName 'Findings.csv'
    if(Test-Path -LiteralPath $findingsPath){
     $rows=@(Import-Csv -LiteralPath $findingsPath)
     $critical=@($rows | Where-Object Status -eq 'Critical').Count
     $warning=@($rows | Where-Object Status -eq 'Warning').Count
     $unknown=@($rows | Where-Object Status -eq 'Unverified').Count
     $summary=if($rows.Count){"Critical: $critical | Warnings: $warning | Unverified: $unknown"}else{'No findings were recorded. Health status is unverified.'}
    }else{$summary='Completed audit found, but findings are unavailable.'}
   }
   $null=LabelAt $content $summary 26 240 640 40 12 $white
   $null=LabelAt $content ('Audit record: '+$(if($latest){$latest.Name}else{'Not yet collected'})) 26 280 640 26 9 $white
   $b=ButtonAt $content 'Start assessment' 26 310 280 46; $b.Add_Click({ShowPage 'Assess'})
   $ready=ButtonAt $content 'Pilot readiness report' 326 310 300 46
   $ready.Add_Click({
    try{
     $rows=@(& (Join-Path $root 'Modules/Pilot-Readiness.ps1'))
     $message=($rows | ForEach-Object { $_.Check+': '+$_.State+' - '+$_.Detail }) -join [Environment]::NewLine
     [void][Windows.Forms.MessageBox]::Show($form,$message,'Pilot readiness')
    }catch{$status.Text='Readiness check failed: '+$_.Exception.Message}
   })
   $help=ButtonAt $content 'Administrator guide' 326 370 300 46
   $help.Add_Click({try{Start-Process notepad.exe -ArgumentList ('"'+(Join-Path $root 'ADMIN-GUIDE.md')+'"') -ErrorAction Stop}catch{$status.Text='Guide unavailable: '+$_.Exception.Message}})
   $b=ButtonAt $content 'Verify USB package' 26 370 280 46
   $b.Add_Click({
    try{$status.Text=(& (Join-Path $root 'Modules/Verify-Package.ps1'))}
    catch{$status.Text='Package verification failed: '+$_.Exception.Message}
   })
  }
  'Assess' {
   $b=ButtonAt $content 'Run initial audit' 26 200 280 46; $b.Add_Click({RunAudit})
   $script:progressBar=New-Object Windows.Forms.ProgressBar
   $script:progressBar.SetBounds(26,280,640,20)
   $script:progressBar.MarqueeAnimationSpeed=25
   $content.Controls.Add($script:progressBar)
   $script:progressLabel=LabelAt $content '' 26 315 640 50 11 $white
   UpdateAuditDisplay
  }
  'Inventory' {
   $selector=New-Object Windows.Forms.ComboBox
   $selector.SetBounds(26,150,260,30); $selector.DropDownStyle='DropDownList'
   $selector.Items.AddRange([object[]]@('Workstations','Software','Storage','Volumes','Memory','Graphics','Findings','Drivers','Updates','AuditContext','Remote Support'))
   $content.Controls.Add($selector)
   $grid=New-Object Windows.Forms.DataGridView
   $grid.SetBounds(26,194,665,245); $grid.ReadOnly=$true
   $grid.Anchor='Top, Bottom, Left, Right'
   $grid.AllowUserToAddRows=$false; $grid.AllowUserToDeleteRows=$false
   $grid.AutoSizeColumnsMode='DisplayedCells'; $grid.BackgroundColor=$navy
   $grid.DefaultCellStyle.BackColor=$panelColor; $grid.DefaultCellStyle.ForeColor=$white
   $grid.Tag=$selector; $selector.Tag=$grid
   $content.Controls.Add($grid)
   $selector.Add_SelectedIndexChanged({param($sender,$eventArgs) ShowInventoryGrid ([string]$sender.SelectedItem) $sender.Tag})
   $selector.SelectedIndex=0
   $b=ButtonAt $content 'Open Excel inventory folder' 26 451 290 40; $b.Add_Click({OpenRecords 'Inventory'})
  }
  'Reports' {
   $b=ButtonAt $content 'View client report' 26 200 280 46; $b.Add_Click({OpenAuditReport 'Client'})
   $b=ButtonAt $content 'View technical report' 326 200 280 46; $b.Add_Click({OpenAuditReport 'Technical'})
   $b=ButtonAt $content 'Open processed reports' 26 260 280 46; $b.Add_Click({OpenRecords 'Reports'})
  }
  'Restore' {
   $tasks=New-Object Windows.Forms.CheckedListBox
   $tasks.SetBounds(26,190,640,170)
   $tasks.CheckOnClick=$true
   $tasks.Items.AddRange([object[]]@('Temporary file cleanup','Create restore point','System integrity verification','Drive analysis','Windows integrity repair','Media-aware drive optimization'))
   $tasks.SetItemChecked(0,$true)
   $content.Controls.Add($tasks)
   $b=ButtonAt $content 'Preview selected maintenance' 26 380 310 46
   $b.Tag=$tasks
   $b.Add_Click({
    param($sender,$eventArgs)
    $keys=@('TempCleanup','RestorePoint','IntegrityScan','DriveAnalysis','IntegrityRepair','DriveOptimize')
    $selected=@(foreach($index in $sender.Tag.CheckedIndices){$keys[$index]})
    if(!$selected.Count){$status.Text='Select at least one task.';return}
    LaunchReview 'Restore.ps1' ('-Mode Preview -TaskList '+($selected -join ',')+' -LogDirectory')
   })
  }
  'Protect' {
   $b=ButtonAt $content 'Run security review' 26 200 280 46; $b.Add_Click({LaunchReview 'Protect.ps1' '-Mode Review -LogDirectory'})
   $b=ButtonAt $content 'Assess available updates' 26 260 280 46; $b.Add_Click({LaunchReview 'Updates.ps1' '-Mode Review -LogDirectory'})
   $b=ButtonAt $content 'Review applications and startup' 26 320 330 46; $b.Add_Click({LaunchReview 'Applications.ps1' '-Mode Review -LogDirectory'})
   $null=LabelAt $content 'Review available updates and startup entries. No applications or startup settings are changed.' 26 380 640 65 11 $white
  }
  'Connect' {
   $enroll=ButtonAt $content 'Record authorized enrollment' 26 380 340 46; $enroll.Add_Click({ShowEnrollmentForm})
   $records=ButtonAt $content 'Open enrollment records' 26 320 340 46; $records.Add_Click({OpenRecords 'Remote-Enrollment'})
   $review=ButtonAt $content 'Review RustDesk installation' 26 260 340 46; $review.Add_Click({LaunchReview 'Connect-Review.ps1' '-LogDirectory'})
   $b=ButtonAt $content 'Open enrollment guide' 26 200 280 46; $b.Add_Click({Start-Process notepad.exe -ArgumentList ('"'+(Join-Path $root 'Modules/Connect-Enrollment.md')+'"')})}
  'Watch' {
   $b=ButtonAt $content 'Generate schedule proposal' 26 200 280 46; $b.Add_Click({LaunchReview 'Watch.ps1' '-OutputDirectory'})
   $b=ButtonAt $content 'Consolidate maintenance history' 26 260 340 46; $b.Add_Click({LaunchReview 'History.ps1' '-LogDirectory'})
   $backup=ButtonAt $content 'Review backup evidence' 26 380 340 46; $backup.Add_Click({LaunchReview 'Backup-Review.ps1' '-LogDirectory'})
   $b=ButtonAt $content 'Open maintenance records' 26 320 340 46; $b.Add_Click({OpenRecords 'Maintenance-History'})
  }
  'Compare' {$b=ButtonAt $content 'Open client records' 26 200 280 46; $b.Add_Click({OpenRecords ''})}
 }
}
$script:navButtons=@{}
$y=175
foreach($name in $pages.Keys){
 $b=ButtonAt $form $name 20 $y 180 44
 $b.Tag=$name
 $script:navButtons[$name]=$b
 $b.Add_Click({param($sender,$eventArgs) ShowPage ([string]$sender.Tag)})
 $y+=48
}
$client.Add_TextChanged({if($script:activePage){ShowPage $script:activePage}})
ShowPage 'Dashboard'
$form.Add_FormClosing({param($sender,$eventArgs)
 if($script:auditProcess -and !$script:auditProcess.HasExited){
  $choice=[Windows.Forms.MessageBox]::Show($form,'An audit is still running. Closing the Command Center does not stop the audit. Keep the USB connected. Close anyway?','Audit in progress',[Windows.Forms.MessageBoxButtons]::YesNo,[Windows.Forms.MessageBoxIcon]::Warning)
  if($choice -ne [Windows.Forms.DialogResult]::Yes){$eventArgs.Cancel=$true}
 }
})
$form.Add_Shown({
 $welcome=New-Object Windows.Forms.Form
 $welcome.Text='Welcome to Nehemiah'
 $welcome.ClientSize=New-Object Drawing.Size(620,405)
 $welcome.StartPosition='CenterParent'
 $welcome.BackColor=$navy
 $welcome.ForeColor=$white
 $welcome.AutoScaleMode='Dpi'
 $welcome.FormBorderStyle='FixedDialog'
 $welcome.ShowInTaskbar=$false
 $welcome.MaximizeBox=$false
 $welcome.MinimizeBox=$false
 $mark=$null
 $splash=$null
 $splashPath=Join-Path $root 'Branding/Splash.png'
 try{
  if(Test-Path -LiteralPath $splashPath -PathType Leaf){
   $splash=[Drawing.Image]::FromFile($splashPath)
  }
 }catch{$splash=$null}
 if($splash){
  $welcome.ClientSize=New-Object Drawing.Size(800,520)
  $mark=New-Object Windows.Forms.PictureBox
  $mark.SetBounds(0,0,800,450)
  $mark.SizeMode='Zoom'
  $mark.Image=$splash
  $welcome.Controls.Add($mark)
  $enter=ButtonAt $welcome 'Enter Command Center' 270 462 260 44
 }else{
 if(Test-Path -LiteralPath $logoPath){
  $mark=New-Object Windows.Forms.PictureBox
  $mark.SetBounds(250,15,120,120); $mark.SizeMode='Zoom'
  $mark.Image=[Drawing.Image]::FromFile($logoPath)
  $welcome.Controls.Add($mark)
 }
 $heading=LabelAt $welcome 'NEHEMIAH' 20 130 580 55 32 $gold
 $heading.TextAlign='MiddleCenter'
 $tag=LabelAt $welcome 'Assess. Restore. Protect.' 20 185 580 36 15 $gold
 $tag.TextAlign='MiddleCenter'
 $notice=LabelAt $welcome 'WORKSTATION MANAGEMENT SUITE | v1.0 RC2' 20 225 580 28 11 $white
 $notice.TextAlign='MiddleCenter'
 $warning=LabelAt $welcome 'AUTHORIZED WINDOWS TEST SYSTEMS ONLY - NOT FOR PRODUCTION' 20 260 580 28 10 $gold
 $warning.TextAlign='MiddleCenter'
 $enter=ButtonAt $welcome 'Enter Command Center' 180 305 260 44
 $enter.DialogResult=[Windows.Forms.DialogResult]::OK
 $welcome.AcceptButton=$enter
 $welcome.CancelButton=$enter
 $credit=LabelAt $welcome 'Created by Cary Ortiz (c) 2026' 20 370 580 25 9 $gold
 $credit.TextAlign='MiddleCenter'

 }
 $enter.DialogResult=[Windows.Forms.DialogResult]::OK
 $welcome.AcceptButton=$enter
 $welcome.CancelButton=$enter
 try{[void]$welcome.ShowDialog($form)}
 finally{if($mark -and $mark.Image){$mark.Image.Dispose()};$welcome.Dispose()}
})
try{[void]$form.ShowDialog()}
finally{$timer.Stop();$timer.Dispose();if($logo -and $logo.Image){$logo.Image.Dispose()};$form.Dispose()}
