"""Preserve completed and incomplete audit evidence from an authorized USB."""
import argparse
import hashlib
import os
import re
import shutil
import stat
import tempfile
from pathlib import Path

CLIENT_ID = re.compile(r"[A-Za-z0-9][A-Za-z0-9 _-]{0,60}")
AUDIT_NAME = re.compile(r"[A-Za-z0-9_-]{1,180}")
FILE_NAME = re.compile(r"[A-Za-z0-9_ .-]{1,100}\.(?:csv|txt|html)", re.I)

def fingerprint(folder):
    """Reject links, unexpected files, and nested paths rather than follow them."""
    if folder.is_symlink() or not folder.is_dir():
        raise ValueError("Unsafe audit folder")
    result = {}
    for path in sorted(folder.iterdir()):
        if not FILE_NAME.fullmatch(path.name) or not stat.S_ISREG(path.lstat().st_mode):
            raise ValueError(f"Unexpected audit entry: {path.name}")
        result[path.name] = hashlib.sha256(path.read_bytes()).hexdigest()
    return result

def import_audits(source, destination, client_id):
    if not CLIENT_ID.fullmatch(client_id):
        raise ValueError("Invalid client ID")
    if source.name != client_id or destination.name != client_id:
        raise ValueError("Both client folder names must match the selected client")
    for path in (source, destination):
        if any(p.is_symlink() for p in (path, *path.parents)):
            raise ValueError("Symlink in client path")
    src = source.resolve() / "Audit-Baselines"
    dst = destination.resolve() / "Audit-Baselines"
    if src == dst or src in dst.parents or dst in src.parents:
        raise ValueError("Source and destination must be separate")
    if src.is_symlink() or not src.is_dir() or dst.is_symlink():
        raise ValueError("Missing or unsafe audit directory")
    dst.mkdir(parents=True, exist_ok=True, mode=0o700)
    counts = {"imported": 0, "unchanged": 0, "conflicts": 0}
    for folder in sorted(src.iterdir()):
        if not AUDIT_NAME.fullmatch(folder.name):
            raise ValueError("Unexpected audit folder name")
        expected = fingerprint(folder)
        target = dst / folder.name
        if target.exists() or target.is_symlink():
            if fingerprint(target) == expected:
                counts["unchanged"] += 1
            else:
                counts["conflicts"] += 1
            continue
        # Stage, verify, and rename under the destination; never modify the USB.
        with tempfile.TemporaryDirectory(prefix=".import-", dir=dst) as tmp:
            stage = Path(tmp) / folder.name
            stage.mkdir(mode=0o700)
            for name in expected:
                with (folder / name).open("rb") as inp, (stage / name).open("xb") as out:
                    os.fchmod(out.fileno(), 0o600)
                    shutil.copyfileobj(inp, out)
            if fingerprint(stage) != expected or fingerprint(folder) != expected:
                raise ValueError("Audit changed during copying; import aborted")
            if target.exists() or target.is_symlink():
                counts["conflicts"] += 1
                continue
            stage.rename(target)
        counts["imported"] += 1
    return counts

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    parser.add_argument("client_id")
    args = parser.parse_args()
    result = import_audits(args.source, args.destination, args.client_id)
    print("; ".join(f"{key}: {value}" for key, value in result.items()))
    if result["conflicts"]:
        raise SystemExit("Conflicting audit folders preserved; review before processing.")
