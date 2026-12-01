"""Nehemiah inventory builder. Run on administrator workstation after collecting Windows audits."""
import argparse
import csv
import os
import re
from datetime import datetime
from uuid import UUID
from pathlib import Path
from collections import defaultdict
from openpyxl import Workbook
from openpyxl.styles import Font, PatternFill, Alignment
from openpyxl.utils import get_column_letter
from openpyxl.worksheet.table import Table, TableStyleInfo

SHEETS = ("Workstations", "Software", "Storage", "Volumes", "Memory", "Graphics", "Updates", "Startup", "Firewall", "Defender", "Events", "Remote Support", "Findings", "Network", "Drivers", "Recovery", "Backup", "Performance", "DeviceErrors", "Encryption", "TPM", "SecureBoot", "PageFile", "PhysicalDisks", "AntivirusProviders", "Battery", "LocalAdministrators", "Activation", "WindowsRelease", "WinRE", "AuditContext")
def read_csv(path):
    with path.open(encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))

def safe(value):
    if value is None:
        return ""
    # Prevent inventory data from becoming executable Excel formulas.
    value = str(value)
    return "'" + value if value.lstrip().startswith(("=", "+", "-", "@")) else value

def enrollment_records(root):
    records = {}
    for path in sorted((root / "Remote-Enrollment").glob("*.csv")):
        for row in read_csv(path):
            try:
                asset = UUID(row.get("AssetID", ""))
                stamp = datetime.fromisoformat(row.get("RecordedAt", "").replace("Z", "+00:00"))
                if not stamp.tzinfo or asset.int in (0, (1 << 128)-1):
                    continue
            except (ValueError, AttributeError, TypeError):
                continue
            state = row.get("Authorization")
            if state not in ("Authorized", "Revoked"):
                continue
            if state == "Authorized" and not re.fullmatch(r"[0-9]{6,16}", row.get("RustDeskID") or ""):
                continue
            key = str(asset)
            # Revocation wins a timestamp tie.
            order = (stamp, state == "Revoked")
            if key not in records or order > records[key][0]:
                fields = {k: row.get(k, "") for k in ("Authorization", "RustDeskID", "ApprovalReference", "UnattendedAccess", "ConnectionTest", "RecordedAt")}
                if state == "Revoked":
                    fields.update(RustDeskID="", UnattendedAccess="Unverified", ConnectionTest="Not tested")
                records[key] = (order, fields)
    return {key: value[1] for key, value in records.items()}

def eligible_audit(folder):
    """New tokenized audits must have their matching completion marker.
    Legacy audits require both generated reports and the workstation inventory.
    """
    token = re.search(r"-([0-9a-fA-F]{32})$", folder.name)
    if token:
        marker = folder / "AuditComplete.txt"
        try:
            return marker.read_text(encoding="utf-8-sig").strip().lower() == token.group(1).lower()
        except (OSError, UnicodeError):
            return False
    return all((folder / name).is_file() for name in ("Workstations.csv", "Technical.html", "Client.html"))

def build(root, output):
    latest = {}
    for path in sorted(root.rglob("Workstations.csv")):
        if path.parent.parent.name != "Audit-Baselines" or not eligible_audit(path.parent):
            continue
        rows = read_csv(path)
        if len(rows) != 1:
            raise ValueError(f"Expected one workstation in {path}")
        row = rows[0]
        identity = (row.get("AssetID") or "").strip().lower()
        if not identity or identity.replace("-", "") in ("0"*32, "f"*32) or identity in ("unknown", "unverified"):
            # Preserve uncertain records rather than merging unrelated machines.
            identity = "unverified:" + str(path.parent.relative_to(root))
        stamp = row.get("AuditDate", "") or path.parent.name
        if identity not in latest or stamp > latest[identity][0]:
            latest[identity] = (stamp, path.parent)
    enrollments = enrollment_records(root)
    wb = Workbook()
    ws = wb.active
    ws.title = "Overview"
    ws.append(["NEHEMIAH | Assess. Restore. Protect."])
    ws.append(["Inventory scope", root.name])
    ws.append(["Latest workstation records", len(latest)])
    ws.append(["Unverified identities", sum(k.startswith("unverified:") for k in latest)])
    ws.append(["Created by Cary Ortiz © 2026"])
    ws.append(["Only latest audit per verified asset; historical audit files retained."])
    ws.column_dimensions["A"].width = 75
    ws.column_dimensions["B"].width = 36
    ws["A1"].font = Font(size=17,bold=True,color="D6AD60")
    ws["A1"].fill = PatternFill("solid",fgColor="101B2A")
    for index, name in enumerate(SHEETS):
        data = []
        for identity, (stamp, folder) in latest.items():
            path = folder / (name + ".csv")
            if path.exists():
                for row in read_csv(path):
                    if name == "Remote Support" and identity in enrollments:
                        row.update(enrollments[identity])
                    row.update({"InventoryKey": identity, "AuditFolder": folder.name})
                    data.append(row)
        sheet = wb.create_sheet(name)
        headers = list(dict.fromkeys(["InventoryKey", "AuditFolder"] + [k for row in data for k in row]))
        sheet.append(headers)
        for row in data:
            sheet.append([safe(row.get(k)) for k in headers])
        for cell in sheet[1]:
            cell.font = Font(bold=True,color="FFFFFF")
            cell.fill = PatternFill("solid",fgColor="101B2A")
            cell.alignment = Alignment(wrap_text=True)
        sheet.freeze_panes = "C2"
        sheet.auto_filter.ref = sheet.dimensions
        for col, name2 in enumerate(headers,1):
            width = max([len(name2)]+[min(55,len(str(r.get(name2,"")))) for r in data])
            sheet.column_dimensions[get_column_letter(col)].width = min(58,max(15,width+3))
        if data:
            t = Table(displayName=f"NehemiahTable{index}",ref=sheet.dimensions)
            t.tableStyleInfo=TableStyleInfo(name="TableStyleMedium2",showRowStripes=True)
            sheet.add_table(t)
    output.parent.mkdir(parents=True,exist_ok=True)
    temp = output.with_name(output.stem+".tmp.xlsx")
    wb.save(temp)
    os.replace(temp,output)
    return len(latest)

if __name__ == "__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("client_folder",type=Path)
    parser.add_argument("output",type=Path)
    args=parser.parse_args()
    if not args.client_folder.is_dir():
        parser.error("Client folder does not exist")
    print(f"Workstations: {build(args.client_folder,args.output)}")
