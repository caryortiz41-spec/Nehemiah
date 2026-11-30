import csv
import tempfile
import unittest
from pathlib import Path
from reporting import render

class ReportTests(unittest.TestCase):
    def test_separation_and_escaping(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)
            def write(name, fields, rows):
                with (p/(name+".csv")).open("w",newline="") as f:
                    w=csv.writer(f); w.writerow(fields); w.writerows(rows)
            write("Workstations",["ComputerName","Serial","Windows"],[["TEST<PC>","private-serial","Windows 11"]])
            write("Findings",["Category","Status","Detail","Recommendation"],[["Backup","Critical","private-detail","Test restore"]])
            write("Remote Support",["RustDeskID"],[["123456789"]])
            write("Startup",["Command"],[["<script>alert(1)</script>"]])
            render(p,{"organization":"Test & Client"})
            client=(p/"Client.html").read_text()
            tech=(p/"Technical.html").read_text()
            for secret in ["private-serial","private-detail","123456789","alert(1)"]:
                self.assertNotIn(secret,client)
                self.assertIn(secret,tech)
            self.assertIn("Urgent attention",client)
            self.assertIn("TEST&lt;PC&gt;",client)
            self.assertIn("Test &amp; Client",client)
            self.assertNotIn("<script>",tech)
    def test_no_findings_is_incomplete(self):
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)
            (p/"Workstations.csv").write_text("ComputerName\nTEST\n")
            render(p,{})
            self.assertIn("Review incomplete",(p/"Client.html").read_text())

    def test_unknown_classification_and_zero(self):
        from reporting import esc
        self.assertEqual(esc(0),"0")
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)
            (p/"Workstations.csv").write_text("ComputerName\nTEST\n")
            (p/"Findings.csv").write_text("Category,Status,Recommendation\nStorage,Unexpected,Review\n")
            render(p,{})
            client=(p/"Client.html").read_text()
            self.assertIn("Review incomplete",client)
            self.assertIn("Not yet verified",client)
