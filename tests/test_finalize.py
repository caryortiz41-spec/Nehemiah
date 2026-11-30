import tempfile
import unittest
from pathlib import Path
from finalize import finalize
from openpyxl import load_workbook

class FinalizeTests(unittest.TestCase):
    def test_complete_workflow(self):
        with tempfile.TemporaryDirectory() as tmp:
            client=Path(tmp)/"TEST-001"
            audit=client/"Audit-Baselines"/"TEST-20261129"
            audit.mkdir(parents=True)
            (audit/"Technical.html").touch()
            (audit/"Client.html").touch()
            (audit/"Workstations.csv").write_text("AssetID,ComputerName,AuditDate\nabc,TEST,2026-11-29\n")
            (audit/"Findings.csv").write_text("Category,Status,Recommendation\nBackup,Unverified,Verify backup\n")
            (audit/"Remote Support.csv").write_text("RustDeskID,Authorization\n001234567,Pending\n")
            self.assertEqual(finalize(client,{"client_id":"TEST-001","organization":"Test client"}),(1,1))
            reports=client/"Reports"/audit.name
            self.assertTrue((reports/"Technical.html").exists())
            self.assertNotIn("001234567",(reports/"Client.html").read_text())
            wb=load_workbook(client/"Inventory"/"Master-Inventory.xlsx")
            self.assertEqual(wb["Remote Support"]["C2"].value,"001234567")
            wb.close()
            self.assertEqual(finalize(client,{"client_id":"TEST-001"}),(1,1))
            with self.assertRaises(ValueError):
                finalize(client,{"client_id":"OTHER"})
