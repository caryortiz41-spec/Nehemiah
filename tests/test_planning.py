import tempfile
import unittest
from pathlib import Path
from planning import plan, compare

class PlanningTests(unittest.TestCase):
    def test_plan_and_comparison(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            a=root/"before"; b=root/"after"
            for folder,date in [(a,"2026-11-28"),(b,"2026-11-29")]:
                folder.mkdir()
                (folder/"Workstations.csv").write_text("AssetID,AuditDate\nabc,"+date+"\n")
            (a/"Findings.csv").write_text("Category,Status,Detail,Recommendation\nBackup,Unverified,Unknown,Test restore\nDisk,Critical,Low space,Review files\n")
            (b/"Findings.csv").write_text("Category,Status\nDisk,Pass\n")
            (a/"Volumes.csv").write_text("DeviceID,Size,FreeSpace\nC:,10737418240,1073741824\n")
            (b/"Volumes.csv").write_text("DeviceID,Size,FreeSpace\nC:,10737418240,3221225472\n")
            tasks=plan(a,"Test",root/"plan.html")
            self.assertEqual(tasks[0]["Priority"],"Critical")
            self.assertTrue(all(t["Execution"]=="Not performed" for t in tasks))
            rows,volumes=compare(a,b,"Test",root/"compare.html")
            self.assertEqual(volumes[0]["Change (GiB)"],"+2.00")
            self.assertIn("not proof of repair",(root/"compare.html").read_text())
            with self.assertRaises(ValueError): compare(b,a,"Test",root/"bad.html")
            (b/"Workstations.csv").write_text("AssetID,AuditDate\nother,2026-11-29\n")
            with self.assertRaises(ValueError): compare(a,b,"Test",root/"bad.html")
