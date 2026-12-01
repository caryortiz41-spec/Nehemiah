import hashlib
import tempfile
import unittest
import zipfile
from pathlib import Path
from package_release import FILES, build

class ReleaseTests(unittest.TestCase):
    def fixture(self, root):
        for name in FILES:
            path = root / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(b"synthetic fixture")
        (root / "Configuration/PRIVATE-001.json").write_text("private")
        (root / "Clients").mkdir()
        (root / "Clients/audit.csv").write_text("private")
    def test_allowlist_manifest_and_no_overwrite(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.fixture(root)
            out = root / "pilot.zip"
            self.assertEqual(build(root, out), len(FILES))
            with zipfile.ZipFile(out) as z:
                self.assertTrue(z.read("Nehemiah/Nehemiah.ps1").startswith(b"\xef\xbb\xbf"))
                self.assertEqual(set(z.namelist()), {"Nehemiah/"+n for n in (*FILES,"SHA256SUMS.txt")})
                for line in z.read("Nehemiah/SHA256SUMS.txt").decode().splitlines():
                    digest, name = line.split("  ./", 1)
                    self.assertEqual(digest, hashlib.sha256(z.read("Nehemiah/"+name)).hexdigest())
            with self.assertRaises(FileExistsError): build(root, out)
    def test_private_marker_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.fixture(root)
            (root / "README.txt").write_text("/home/example/private")
            with self.assertRaisesRegex(ValueError, "Private marker"): build(root, root/"pilot.zip")
            self.assertFalse((root/"pilot.zip").exists())
    def test_missing_file_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.fixture(root)
            (root / "Nehemiah.ps1").unlink()
            with self.assertRaisesRegex(ValueError, "Missing"): build(root, root/"pilot.zip")
    def test_symlink_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            self.fixture(root)
            (root/"Nehemiah.ps1").unlink()
            (root/"Nehemiah.ps1").symlink_to(root/"README.txt")
            with self.assertRaisesRegex(ValueError, "Symlink"): build(root, root/"pilot.zip")

    def test_optional_splash_included_and_hashed(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            self.fixture(root)
            splash=root/"Branding/Splash.png"
            splash.write_bytes(b"synthetic artwork")
            out=root/"pilot.zip"
            self.assertEqual(build(root,out),len(FILES)+1)
            with zipfile.ZipFile(out) as z:
                self.assertEqual(z.read("Nehemiah/Branding/Splash.png"),b"synthetic artwork")
                self.assertIn(hashlib.sha256(splash.read_bytes()).hexdigest()+"  ./Branding/Splash.png",z.read("Nehemiah/SHA256SUMS.txt").decode())
