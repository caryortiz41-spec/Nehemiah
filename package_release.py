"""Build a sanitized, review-only pilot ZIP from an explicit source allowlist."""
import argparse
import hashlib
import re
import zipfile
from pathlib import Path

FILES = (
    "ADMIN-GUIDE.md", "DEPLOYMENT-CHECKLIST.md", "FRIEND-TEST.txt",
    "Launch-Nehemiah.cmd", "Nehemiah-GUI.ps1", "Nehemiah.ps1",
    "PILOT-README.txt", "README.txt", "WINDOWS-TEST.md",
    "Branding/Logo.png", "Branding/Logo.svg", "Branding/Nehemiah.ico",
    "Configuration/TEST-001.json",
    "Modules/Applications.ps1", "Modules/Backup-Review.ps1",
    "Modules/Connect-Enrollment.md", "Modules/Connect-Record.ps1",
    "Modules/Connect-Review.ps1", "Modules/ExtendedAudit.ps1",
    "Modules/Findings.ps1", "Modules/History.ps1", "Modules/Pilot-Readiness.ps1",
    "Modules/Protect.ps1", "Modules/Restore.ps1", "Modules/Startup-Check.ps1",
    "Modules/Updates.ps1", "Modules/Verify-Package.ps1", "Modules/Watch.ps1",
)
REPLACEMENTS = ()
PRIVATE = re.compile(r"/home/[^/\s]+/|/media/[^/\s]+/|@(?:gmail|proton)\.(?:com|me)", re.I)

def collect(root):
    root = root.resolve(strict=True)
    result = {}
    optional = ("Branding/Splash.png",) if (root / "Branding/Splash.png").exists() or (root / "Branding/Splash.png").is_symlink() else ()
    for name in (*FILES, *optional):
        path = root / name
        if any(p.is_symlink() for p in (path, *path.parents) if p != root and root in p.parents):
            raise ValueError(f"Symlink not permitted: {name}")
        if not path.is_file() or not path.resolve().is_relative_to(root):
            raise ValueError(f"Missing or unsafe source: {name}")
        data = path.read_bytes()
        if path.suffix.lower() not in (".png", ".ico"):
            content = data.decode("utf-8-sig")
            for old, new in REPLACEMENTS:
                content = content.replace(old, new)
            if PRIVATE.search(content):
                raise ValueError(f"Private marker in {name}")
            data = content.encode("utf-8-sig" if path.suffix.lower() == ".ps1" else "utf-8")
        result[name] = data
    return result

def build(root, output):
    """Never overwrite an existing archive; include only allowlisted files."""
    payload = collect(root)
    payload["SHA256SUMS.txt"] = "".join(
        f"{hashlib.sha256(data).hexdigest()}  ./{name}\n"
        for name, data in sorted(payload.items())
    ).encode("utf-8")
    with zipfile.ZipFile(output, "x", zipfile.ZIP_DEFLATED) as archive:
        for name, data in sorted(payload.items()):
            archive.writestr("Nehemiah/" + name, data)
    with zipfile.ZipFile(output) as archive:
        if archive.testzip() is not None:
            raise ValueError("ZIP integrity check failed")
        if set(archive.namelist()) != {"Nehemiah/" + n for n in payload}:
            raise ValueError("Unexpected archive entries")
        for name, data in payload.items():
            if archive.read("Nehemiah/" + name) != data:
                raise ValueError(f"Archive verification failed: {name}")
    return len(payload) - 1

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--source", type=Path, default=Path(__file__).resolve().parent)
    args = parser.parse_args()
    count = build(args.source, args.output)
    print(f"Verified {count} release files plus manifest: {args.output}")
