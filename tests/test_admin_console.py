import json
import tempfile
import unittest
from pathlib import Path
from admin_console import profiles, private_client, discover, process

class AdminConsoleTests(unittest.TestCase):
    def test_profiles_and_private_storage(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            cfg=root/"Configuration"
            cfg.mkdir()
            (cfg/"TEST-001.json").write_text(json.dumps({"client_id":"TEST-001","organization":"Synthetic"}))
            (cfg/"wrong.json").write_text(json.dumps({"client_id":"OTHER"}))
            self.assertEqual(list(profiles(cfg)),["TEST-001"])
            store=root/"private"/"Clients"
            target=private_client(store,"TEST-001")
            self.assertEqual(target.stat().st_mode & 0o777,0o700)
            target.chmod(0o755)
            with self.assertRaises(ValueError):
                private_client(store,"TEST-001")

    def test_discover_and_process(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            usb=root/"USB"
            src=usb/"Pilot-test"/"Clients"/"TEST-001"
            audit=src/"Audit-Baselines"/("PC-"+"a"*32)
            audit.mkdir(parents=True)
            (audit/"Workstations.csv").write_text("AssetID,ComputerName,AuditDate\nabc,TEST,2026-11-29\n")
            (audit/"AuditComplete.txt").write_text("a"*32)
            store=root/"private"/"Clients"
            profile={"client_id":"TEST-001","organization":"Synthetic"}
            self.assertEqual(discover("TEST-001",[usb]),[src])
            counts, result=process(src,store,profile)
            self.assertEqual(counts["imported"],1)
            self.assertEqual(result,(1,1))
            self.assertTrue((store/"TEST-001"/"Inventory"/"Master-Inventory.xlsx").exists())
            (audit/"Workstations.csv").write_text("changed")
            counts, result=process(src,store,profile)
            self.assertEqual(counts["conflicts"],1)
            self.assertIsNone(result)
