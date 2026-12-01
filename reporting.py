"""Generate separate client and administrator HTML reports from an audit directory."""
import argparse
import csv
import html
import json
from pathlib import Path
from collections import Counter

def esc(value):
    return html.escape(str(value if value is not None else ""), quote=True)

def read(folder, name):
    path = folder / (name + ".csv")
    if not path.exists():
        return []
    with path.open(encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))

STYLE = """
*{box-sizing:border-box}body{margin:0;background:#edf0f4;color:#172437;font:15px/1.55 Arial,sans-serif}
main{max-width:1160px;margin:24px auto;background:white;padding:32px}
header{background:#101b2a;color:#e9edf2;padding:26px;border-bottom:5px solid #d6ad60}
.brand{font-size:30px;font-weight:800;letter-spacing:4px;color:#d6ad60}
.tag{color:#e3c78d;letter-spacing:1px}h1,h2{line-height:1.2}h2{border-bottom:1px solid #dce1e8;padding-bottom:9px;margin-top:30px}
.metrics{display:flex;flex-wrap:wrap;gap:12px;margin:20px 0}.metric{border:1px solid #dce1e8;padding:14px;min-width:130px;flex:1}.metric strong{font-size:24px;display:block}
table{border-collapse:collapse;width:100%;font-size:13px;margin:12px 0}th,td{text-align:left;padding:9px;border:1px solid #dce1e8;overflow-wrap:anywhere;vertical-align:top}th{background:#101b2a;color:white}tr:nth-child(even){background:#f4f6f8}
.critical{color:#a31c25;font-weight:bold}.warning{color:#885400;font-weight:bold}.pass{color:#12633d;font-weight:bold}.unverified{color:#536174;font-weight:bold}
footer{margin-top:35px;border-top:1px solid #dce1e8;padding-top:10px;font-size:11px;color:#536174;text-align:right}pre{white-space:pre-wrap;overflow-wrap:anywhere}
@media print{body{background:white}main{margin:0;padding:0;max-width:none}header,th{-webkit-print-color-adjust:exact;print-color-adjust:exact}tr{break-inside:avoid}h2{break-after:avoid}}
"""
def table(rows, columns=None):
    if not rows:
        return "<p>No records collected; absence is not proof of health.</p>"
    columns = columns or list(dict.fromkeys(k for r in rows for k in r))
    result = "<table><thead><tr>" + "".join("<th>"+esc(k)+"</th>" for k in columns) + "</tr></thead><tbody>"
    for row in rows:
        result += "<tr>"
        for key in columns:
            value = row.get(key, "")
            cls = value.lower() if key == "Status" and value in ("Critical","Warning","Pass","Unverified") else ""
            result += '<td class="'+cls+'">'+esc(value)+'</td>'
        result += "</tr>"
    return result + "</tbody></table>"

def document(title, organization, body, kind):
    return ('<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">'
            '<title>'+esc(title)+'</title><style>'+STYLE+'</style><main><header>'
            '<svg width="54" height="54" viewBox="0 0 100 100" aria-hidden="true"><path d="M12 22H28V35H42V22H58V35H72V22H88V84H12Z M12 51H88 M12 68H88 M36 35V51 M64 35V51 M26 51V68 M74 51V68 M50 68V84" fill="none" stroke="#d6ad60" stroke-width="4"/></svg>'
            '<div class="brand">NEHEMIAH</div><div class="tag">Assess. Restore. Protect.</div><h1>'+esc(title)+'</h1><p>'+esc(organization)+' | '+esc(kind)+'</p></header>'
            +body+'<footer>Created by Cary Ortiz © 2026 | Nehemiah development v1.0-RC2</footer></main></html>')

def render(folder, profile, output=None):
    output = output or folder
    output.mkdir(parents=True, exist_ok=True)
    assets = read(folder,"Workstations")
    if len(assets) != 1:
        raise ValueError("Expected exactly one workstation record")
    asset = assets[0]
    findings = read(folder,"Findings")
    counts = Counter(r.get("Status") if r.get("Status") in ("Critical","Warning","Pass","Unverified","Informational") else "Unverified" for r in findings)
    org = profile.get("organization", "Unspecified client")
    overall = ("Urgent attention" if counts["Critical"] else "Maintenance recommended" if counts["Warning"] else "Review incomplete" if not findings or counts["Unverified"] else "No critical or warning findings recorded")
    metrics = '<div class="metrics">' + "".join('<div class="metric"><strong>'+str(counts[s])+'</strong>'+s+'</div>' for s in ("Critical","Warning","Pass","Unverified")) + '</div>'
    intro = '<h2>Assessment: '+esc(overall)+'</h2><p>Baseline audit only. No maintenance actions are documented by this report. Results describe collected evidence, not a guarantee of security.</p>'+metrics
    # Client output deliberately excludes identifiers, startup commands, account names, and raw diagnostic exports.
    simple = {"Critical":"Urgent attention","Warning":"Needs attention","Pass":"Check passed","Unverified":"Not yet verified","Informational":"For reference"}
    client_rows = [{"Area":r.get("Category",""),"Status":simple.get(r.get("Status"),"Not yet verified"),"Next step":r.get("Recommendation","")} for r in findings]
    client_body = intro + '<h2>Your computer</h2>'+table([asset],["ComputerName","Manufacturer","Model","Windows","RAMGB","AuditDate"]) + '<h2>What we checked and what comes next</h2>'+table(client_rows)
    tech_body = intro + '<h2>Workstation identity</h2>'+table(assets)
    for path in sorted(folder.glob("*.csv")):
        if path.stem == "Workstations":
            continue
        tech_body += '<h2>'+esc(path.stem)+'</h2>'+table(read(folder,path.stem))
    errors = folder/"Audit-errors.txt"
    if errors.exists():
        tech_body += '<h2>Collection errors</h2><pre>'+esc(errors.read_text(encoding="utf-8-sig",errors="replace"))+'</pre>'
    (output/"Client.html").write_text(document("Technology Health Assessment",org,client_body,"Client summary"),encoding="utf-8")
    (output/"Technical.html").write_text(document("Technical Workstation Audit",org,tech_body,"Restricted administrator report"),encoding="utf-8")

if __name__ == "__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("audit",type=Path)
    parser.add_argument("profile",type=Path)
    parser.add_argument("--output",type=Path)
    args=parser.parse_args()
    render(args.audit,json.loads(args.profile.read_text(encoding="utf-8-sig")),args.output)
