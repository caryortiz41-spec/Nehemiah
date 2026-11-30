"""Finalize a collected client audit on administrator workstation without modifying audited PCs."""
import argparse
import json
from pathlib import Path
from inventory import build, eligible_audit
from reporting import render

def finalize(client, profile):
    if not client.is_dir():
        raise ValueError("Client directory not found")
    if profile.get("client_id") != client.name:
        raise ValueError("Client profile does not match folder name")
    audits = sorted(path for path in (client / "Audit-Baselines").glob("*/Workstations.csv") if eligible_audit(path.parent))
    if not audits:
        raise ValueError("No eligible completed workstation audits found")
    results = client / "Reports"
    for path in audits:
        render(path.parent, profile, results / path.parent.name)
    count = build(client, client / "Inventory" / "Master-Inventory.xlsx")
    return len(audits), count

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("client", type=Path)
    parser.add_argument("profile", type=Path)
    args = parser.parse_args()
    profile = json.loads(args.profile.read_text(encoding="utf-8-sig"))
    audits, assets = finalize(args.client, profile)
    print(f"Reports generated: {audits*2}; inventory assets: {assets}")
