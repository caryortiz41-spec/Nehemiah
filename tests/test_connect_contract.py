import unittest
from pathlib import Path

class ConnectContract(unittest.TestCase):
    def test_review_only(self):
        root=Path(__file__).resolve().parents[1]
        source=(root/"Modules/Connect-Review.ps1").read_text()
        gui=(root/"Nehemiah-GUI.ps1").read_text()
        for marker in ("Get-FileHash","Get-AuthenticodeSignature","Mismatch - do not execute","Get-Service","Manual verification required"):
            self.assertIn(marker,source)
        for marker in ("Start-Process","Set-Service","--password","--silent-install"):
            self.assertNotIn(marker,source)
        self.assertIn("LaunchReview 'Connect-Review.ps1'",gui)

    def test_enrollment_form_requires_attestation(self):
        root=Path(__file__).resolve().parents[1]
        gui=(root/"Nehemiah-GUI.ps1").read_text()
        record=(root/"Modules/Connect-Record.ps1").read_text()
        self.assertIn("if(!$attest.Checked)",gui)
        self.assertIn("Modules/Connect-Record.ps1",gui)
        self.assertIn("Operator attestation",record)
        self.assertIn("Revocation must be performed separately",record)
        self.assertNotIn("Start-Process",record)

    def test_explicit_installer_review_is_paired_and_nonexecuting(self):
        source=(Path(__file__).resolve().parents[1]/"Modules/Connect-Review.ps1").read_text()
        self.assertIn("[bool]$InstallerPath -ne [bool]$ExpectedSHA256",source)
        self.assertIn("^[0-9a-fA-F]{64}$",source)
        self.assertIn("publisher verification still required",source)
        self.assertIn("Operator-supplied digest",source)
        self.assertIn("Review does not authorize or execute installation.",source)
        self.assertNotIn("Start-Process",source)
