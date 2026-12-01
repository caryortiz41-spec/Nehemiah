import tempfile
import unittest
from pathlib import Path
from import_audits import import_audits

class ImportTests(unittest.TestCase):
    def test_import_repeat_and_conflict(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            src=root/"usb"/"TEST-001"
            dst=root/"local"/"TEST-001"
            audit=src/"Audit-Baselines"/"PC-20261201"
            audit.mkdir(parents=True)
            original=audit/"Workstations.csv"
            original.write_text("original")
            self.assertEqual(import_audits(src,dst,"TEST-001")["imported"],1)
            target=dst/"Audit-Baselines"/audit.name/"Workstations.csv"
            self.assertEqual(target.read_text(),"original")
            self.assertEqual(import_audits(src,dst,"TEST-001")["unchanged"],1)
            original.write_text("changed")
            self.assertEqual(import_audits(src,dst,"TEST-001")["conflicts"],1)
            self.assertEqual(target.read_text(),"original")
            self.assertEqual(original.read_text(),"changed")

    def test_wrong_client_and_symlink_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            src=root/"usb"/"TEST-001"
            dst=root/"local"/"TEST-001"
            audit=src/"Audit-Baselines"/"PC-20261201"
            audit.mkdir(parents=True)
            with self.assertRaises(ValueError):
                import_audits(src,dst,"OTHER")
            secret=root/"secret.txt"
            secret.write_text("private")
            (audit/"Audit-errors.txt").symlink_to(secret)
            with self.assertRaises(ValueError):
                import_audits(src,dst,"TEST-001")

    def test_incomplete_evidence_preserved(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            src=root/"usb"/"TEST-001"
            dst=root/"local"/"TEST-001"
            audit=src/"Audit-Baselines"/("PC-"+"a"*32)
            audit.mkdir(parents=True)
            (audit/"Progress.txt").write_text("Interrupted")
            self.assertEqual(import_audits(src,dst,"TEST-001")["imported"],1)
            from inventory import eligible_audit
            self.assertFalse(eligible_audit(dst/"Audit-Baselines"/audit.name))
