import csv
import tempfile
import unittest
from pathlib import Path
from openpyxl import load_workbook
from inventory import build

class InventoryTest(unittest.TestCase):
    def test_latest_and_unknown_and_formula(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            def audit(folder,asset,stamp,name):
                p=root/"Audit-Baselines"/folder
                p.mkdir(parents=True)
                (p/"Technical.html").touch()
                (p/"Client.html").touch()
                with (p/"Workstations.csv").open("w",newline="") as f:
                    w=csv.writer(f); w.writerow(["AssetID","AuditDate","ComputerName"]); w.writerow([asset,stamp,name])
                with (p/"Software.csv").open("w",newline="") as f:
                    w=csv.writer(f); w.writerow(["DisplayName"]); w.writerow(["=1+1"])
            audit("old","abc","2026-01-01","old")
            audit("new","ABC","2026-02-01","new")
            audit("unknown1","","2026-02-01","one")
            audit("unknown2","","2026-02-01","two")
            out=root/"Master.xlsx"
            self.assertEqual(build(root,out),3)
            wb=load_workbook(out)
            rows=list(wb["Workstations"].values)
            self.assertNotIn("old",[r[-1] for r in rows[1:]])
            self.assertIn("new",[r[-1] for r in rows[1:]])
            self.assertEqual(wb["Software"]["C2"].data_type,"s")
            self.assertIn("Remote Support",wb.sheetnames)
            wb.close()
    def test_enrollment_and_revocation(self):
        from inventory import enrollment_records
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            asset="12345678-1234-4234-8234-123456789012"
            folder=root/"Audit-Baselines"/"test"
            folder.mkdir(parents=True)
            (folder/"Technical.html").touch()
            (folder/"Client.html").touch()
            (folder/"Workstations.csv").write_text("AssetID,AuditDate,ComputerName\n"+asset+",2026-01-01,TEST\n")
            (folder/"Remote Support.csv").write_text("AssetID,RustDeskID,Authorization\n"+asset+",Unverified,Unverified\n")
            records=root/"Remote-Enrollment"
            records.mkdir()
            header="AssetID,RecordedAt,RustDeskID,Authorization,ApprovalReference,UnattendedAccess,ConnectionTest\n"
            (records/"a.csv").write_text(header+asset+",2026-02-01T00:00:00+00:00,001234567,Authorized,TEST-1,Enabled,Passed\n")
            out=root/"Master.xlsx"
            build(root,out)
            wb=load_workbook(out)
            rows=list(wb["Remote Support"].values)
            self.assertEqual(rows[1][rows[0].index("RustDeskID")],"001234567")
            wb.close()
            (records/"b.csv").write_text(header+asset+",2026-02-02T00:00:00+00:00,,Revoked,TEST-2,Unverified,Not tested\n")
            self.assertEqual(enrollment_records(root)[asset]["RustDeskID"],"")
            build(root,out)
            wb=load_workbook(out)
            rows=list(wb["Remote Support"].values)
            self.assertEqual(rows[1][rows[0].index("Authorization")],"Revoked")
            self.assertIsNone(rows[1][rows[0].index("RustDeskID")])
            wb.close()
    def test_incomplete_tokenized_audit_excluded(self):
        from inventory import eligible_audit
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            token="a"*32
            folder=root/"Audit-Baselines"/("TEST-"+token)
            folder.mkdir(parents=True)
            (folder/"Workstations.csv").write_text("AssetID,AuditDate,ComputerName\nabc,2026-11-30,TEST\n")
            self.assertFalse(eligible_audit(folder))
            (folder/"AuditComplete.txt").write_text("b"*32)
            self.assertFalse(eligible_audit(folder))
            self.assertEqual(build(root,root/"Master.xlsx"),0)
            (folder/"AuditComplete.txt").write_text(token)
            self.assertTrue(eligible_audit(folder))
            self.assertEqual(build(root,root/"Master.xlsx"),1)
if __name__=="__main__":
    unittest.main()
