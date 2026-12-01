import unittest
from pathlib import Path

class GuiContract(unittest.TestCase):
    def test_review_only_routes(self):
        root=Path(__file__).resolve().parents[1]
        source=(root/"Nehemiah-GUI.ps1").read_text()
        for module in ("Restore.ps1","Protect.ps1","Watch.ps1","Connect-Enrollment.md"):
            self.assertTrue((root/"Modules"/module).exists())
            self.assertIn(module,source)
        self.assertIn("-Mode Preview",source)
        self.assertIn("-Mode Review",source)
        self.assertNotIn("-Mode Apply",source)
        self.assertIn("ValidClient",source)

    def test_audit_progress_and_preview_selection(self):
        root=Path(__file__).resolve().parents[1]
        gui=(root/"Nehemiah-GUI.ps1").read_text()
        audit=(root/"Nehemiah.ps1").read_text()
        restore=(root/"Modules"/"Restore.ps1").read_text()
        self.assertIn("Windows.Forms.ProgressBar",gui)
        self.assertIn("Finished: *",gui)
        self.assertIn("Finished: ",audit)
        self.assertIn("AuditComplete.txt",gui)
        self.assertIn("ExitCode -eq 0",gui)
        self.assertIn("CheckedListBox",gui)
        self.assertIn("-Mode Preview -TaskList",gui)
        self.assertIn("Invalid maintenance task list.",restore)
        self.assertNotIn("-Mode Apply",gui)

    def test_completion_marker_and_storage_evidence(self):
        root=Path(__file__).resolve().parents[1]
        gui=(root/"Nehemiah-GUI.ps1").read_text()
        findings=(root/"Modules/Findings.ps1").read_text()
        self.assertIn("$markerValid -and $script:auditProcess.ExitCode -eq 0",gui)
        self.assertIn(".Trim() -eq $script:auditToken",gui)
        self.assertIn("[double]::TryParse($v.FreeSpace",findings)
        self.assertIn("$free -lt 0",findings)
        self.assertIn("No physical disk health evidence collected",findings)

    def test_layout_and_empty_findings(self):
        gui=(Path(__file__).resolve().parents[1]/"Nehemiah-GUI.ps1").read_text()
        self.assertIn("$form.AutoScaleMode='Dpi'",gui)
        self.assertIn("$status.Anchor='Bottom, Left, Right'",gui)
        self.assertIn("$content.AutoScroll=$true",gui)
        self.assertIn("$grid.Anchor='Top, Bottom, Left, Right'",gui)
        self.assertIn("No findings were recorded. Health status is unverified.",gui)

    def test_optional_startup_artwork(self):
        gui=(Path(__file__).resolve().parents[1]/"Nehemiah-GUI.ps1").read_text()
        self.assertIn("Branding/Splash.png",gui)
        self.assertIn("catch{$splash=$null}",gui)
        self.assertIn("if($splash){",gui)
        self.assertIn("Enter Command Center",gui)

    def test_audit_context_read_only(self):
        root=Path(__file__).resolve().parents[1]
        audit=(root/"Nehemiah.ps1").read_text()
        gui=(root/"Nehemiah-GUI.ps1").read_text()
        self.assertIn("SaveCsv 'AuditContext'",audit)
        self.assertIn("WindowsBuiltInRole]::Administrator",audit)
        self.assertIn("PartOfDomain",audit)
        self.assertNotIn("-Verb RunAs",audit)
        self.assertIn("'AuditContext'",gui)
        findings=(root/"Modules/Findings.ps1").read_text()
        self.assertIn("EffectiveAdministrator",findings)
        self.assertIn("privileges do not establish consent",findings)
