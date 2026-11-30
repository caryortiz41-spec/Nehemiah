"""Static guard checks only. Windows behavior requires separate testing."""
import unittest
from pathlib import Path

class RestoreContractTests(unittest.TestCase):
    def test_default_is_preview(self):
        source=(Path(__file__).resolve().parents[1]/"Modules/Restore.ps1").read_text()
        self.assertIn("$Mode='Preview'",source)
        self.assertIn("SupportsShouldProcess=$true",source)
        self.assertIn("Document client approval",source)
        self.assertIn("Administrator session required",source)
        self.assertIn("ReparsePoint",source)
        self.assertIn("AddDays(-14)",source)
        self.assertNotIn("Remove-Item -Recurse",source)
        self.assertNotIn("Restart-Computer",source)
        self.assertIn("'/verifyonly'",source)

    def test_advanced_maintenance_guards(self):
        source=(Path(__file__).resolve().parents[1]/"Modules/Restore.ps1").read_text()
        self.assertIn("RecoveryVerification",source)
        self.assertIn("Record verified backup and recovery readiness",source)
        self.assertIn("Assert-HealthySystemStorage",source)
        self.assertIn("'/RestoreHealth','/NoRestart'",source)
        self.assertIn("'/scannow'",source)
        self.assertIn("'/O','/U','/V'",source)
        self.assertGreaterEqual(source.count("Assert-HealthySystemStorage"),3)
