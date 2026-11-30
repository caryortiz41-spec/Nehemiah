"""Static checks; Windows Update COM behavior needs Windows pilot."""
import unittest
from pathlib import Path

class UpdatesContract(unittest.TestCase):
    def test_review_only(self):
        root=Path(__file__).resolve().parents[1]
        source=(root/"Modules/Updates.ps1").read_text()
        gui=(root/"Nehemiah-GUI.ps1").read_text()
        self.assertIn("ValidateSet('Review')",source)
        self.assertIn("CreateUpdateSearcher()",source)
        self.assertIn("IsInstalled=0",source)
        self.assertIn("RebootRequired",source)
        self.assertIn("Manual review required",source)
        self.assertNotIn("CreateUpdateInstaller",source)
        self.assertNotIn("CreateUpdateDownloader",source)
        self.assertIn("LaunchReview 'Updates.ps1' '-Mode Review",gui)

    def test_approved_installer_is_separate_and_guarded(self):
        root=Path(__file__).resolve().parents[1]
        source=(root/"Modules/Install-ApprovedUpdate.ps1").read_text()
        gui=(root/"Nehemiah-GUI.ps1").read_text()
        for marker in ("$Mode='Preview'", "SupportsShouldProcess=$true",
                       "ApprovalReference", "RecoveryVerification",
                       "Administrator session required", "RevisionNumber=$Revision",
                       "EulaAccepted", "CanRequestUserInput", "RebootRequired",
                       "ShouldProcess", "GetUpdateResult(0)"):
            self.assertIn(marker,source)
        self.assertLess(source.index("if($Mode -eq 'Preview')"),source.index("CreateUpdateDownloader"))
        self.assertLess(source.index("ShouldProcess($env:COMPUTERNAME"),source.index("CreateUpdateDownloader"))
        self.assertNotIn("Restart-Computer",source)
        self.assertNotIn("Install-ApprovedUpdate.ps1",gui)

    def test_application_review_and_install_separation(self):
        root=Path(__file__).resolve().parents[1]
        review=(root/"Modules/Applications.ps1").read_text()
        install=(root/"Modules/Install-ApprovedApplication.ps1").read_text()
        gui=(root/"Nehemiah-GUI.ps1").read_text()
        self.assertIn("Win32_StartupCommand",review)
        self.assertIn("list --upgrade-available --disable-interactivity",review)
        self.assertIn("ValidateSet('Review')",review)
        self.assertIn("LaunchReview 'Applications.ps1' '-Mode Review",gui)
        self.assertNotIn("Install-ApprovedApplication.ps1",gui)
        for token in ("$Mode='Preview'","ApprovalReference","RecoveryVerification","--exact","--version","ShouldProcess"):
            self.assertIn(token,install)
        self.assertLess(install.index("if($Mode -eq 'Preview')"),install.index("Invoke-WinGet (@('upgrade')"))
        for flag in ("--all","--force","--ignore-security-hash","--accept-package-agreements","--allow-reboot"):
            self.assertNotIn(flag,install)
