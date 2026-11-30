"""Static safeguards; not a substitute for Windows execution tests."""
import unittest
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]/"Modules"

class ProtectWatchTests(unittest.TestCase):
    def test_protect_defaults_and_gates(self):
        source=(ROOT/"Protect.ps1").read_text()
        for required in ("$Mode='Review'","SupportsShouldProcess=$true","ApprovalReference","Administrator session required","AMRunningMode","ShouldProcess"):
            self.assertIn(required,source)
        for prohibited in ("Set-MpPreference","Set-NetFirewallProfile","Restart-Computer","Disable-"):
            self.assertNotIn(prohibited,source)
    def test_watch_only_proposes(self):
        source=(ROOT/"Watch.ps1").read_text()
        self.assertIn("Every 2 days",source)
        self.assertIn("Export-Csv",source)
        self.assertIn("No scheduled tasks were created",source)
        for prohibited in ("Register-ScheduledTask","schtasks.exe","Set-ScheduledTask"):
            self.assertNotIn(prohibited,source)

    def test_separate_restore_schedule_guards(self):
        source=(ROOT/"Install-WatchRestorePoint.ps1").read_text()
        gui=(ROOT.parent/"Nehemiah-GUI.ps1").read_text()
        for required in ("$Mode='Preview'","ApprovalReference","RecoveryVerification","Administrator session required","ShouldProcess","-DaysInterval 2","Get-ComputerRestorePoint","-MultipleInstances IgnoreNew","no overwrite performed","Unregister-ScheduledTask"):
            self.assertIn(required,source)
        self.assertLess(source.index("if($Mode -eq 'Preview')"),source.index("Register-ScheduledTask"))
        self.assertNotIn("ExecutionPolicy Bypass",source)
        self.assertNotIn("Enable-ComputerRestore",source)
        self.assertNotIn("Install-WatchRestorePoint.ps1",gui)

    def test_defender_schedule_separate_and_guarded(self):
        source=(ROOT/"Install-WatchDefender.ps1").read_text()
        gui=(ROOT.parent/"Nehemiah-GUI.ps1").read_text()
        for token in ("$Mode='Preview'","ApprovalReference","Administrator session required","AMRunningMode","ShouldProcess","Update-MpSignature","Start-MpScan -ScanType QuickScan","-MultipleInstances IgnoreNew","no overwrite performed"):
            self.assertIn(token,source)
        self.assertNotIn("Install-WatchDefender.ps1",gui)
        self.assertNotIn("Set-MpPreference",source)
    def test_history_evidence_only(self):
        source=(ROOT/"History.ps1").read_text()
        self.assertIn("Import-Csv",source)
        self.assertIn("Evidence=$file.Name",source)
        self.assertIn("History-summary-",source)
        self.assertNotIn("Remove-Item",source)

    def test_backup_review_does_not_claim_recovery(self):
        source=(ROOT/"Backup-Review.ps1").read_text()
        self.assertIn("Synology|Active Backup|Windows Backup",source)
        self.assertIn("Get-WinEvent",source)
        self.assertIn("Record 'Recovery readiness' 'Unverified'",source)
        self.assertNotIn("Start-Service",source)
        self.assertNotIn("wbadmin",source)
