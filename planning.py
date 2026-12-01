"""Read-only planning and comparison of collected audit evidence."""
import argparse
from collections import Counter
from pathlib import Path
from datetime import datetime
from inventory import eligible_audit
from reporting import read, table, document, esc

def require_complete(folder):
    if not eligible_audit(folder):
        raise ValueError("Audit is incomplete or missing completion evidence")

def identity(folder):
    require_complete(folder)
    rows=read(folder,"Workstations")
    if len(rows)!=1:
        raise ValueError("Expected one workstation record")
    key=(rows[0].get("AssetID") or "").strip().lower()
    if not key or key in ("unknown","unverified") or key.replace("-","") in ("0"*32,"f"*32):
        raise ValueError("Cannot compare an unverified asset identity")
    return key

def plan(folder, organization, output):
    require_complete(folder)
    rows=read(folder,"Findings")
    priority={"Critical":0,"Warning":1,"Unverified":2}
    tasks=[{"Priority":r["Status"],"Area":r.get("Category",""),"Evidence":r.get("Detail",""),
            "Proposed action":r.get("Recommendation",""),"Approval":"Pending","Execution":"Not performed"}
           for r in rows if r.get("Status") in priority]
    tasks.sort(key=lambda r:priority[r["Priority"]])
    body="<h2>Proposed maintenance work</h2><p>Review backup and recovery readiness before changes. This plan is not authorization and no work has been executed.</p>"+table(tasks)
    output.parent.mkdir(parents=True,exist_ok=True)
    output.write_text(document("Maintenance Plan",organization,body,"Administrator review"),encoding="utf-8")
    return tasks

def compare(before,after,organization,output):
    if identity(before)!=identity(after):
        raise ValueError("Audits refer to different assets")
    a=read(before,"Workstations")[0]; b=read(after,"Workstations")[0]
    try:
        first=datetime.fromisoformat(a["AuditDate"].replace("Z","+00:00"))
        second=datetime.fromisoformat(b["AuditDate"].replace("Z","+00:00"))
        ordered=first < second
    except (ValueError, KeyError, TypeError):
        raise ValueError("Audit dates must be valid and use compatible time zones") from None
    if not ordered:
        raise ValueError("Audits must be in chronological order")
    left=Counter((r.get("Category",""),r.get("Status","Unverified")) for r in read(before,"Findings"))
    right=Counter((r.get("Category",""),r.get("Status","Unverified")) for r in read(after,"Findings"))
    rows=[{"Area":k[0],"Classification":k[1],"Before":str(left[k]),"After":str(right[k])} for k in sorted(left.keys()|right.keys())]
    body="<h2>Audit evidence comparison</h2><p>"+esc(a["AuditDate"])+" to "+esc(b["AuditDate"])+"</p><p>Differences reflect collected evidence only. A missing finding is not proof of repair. Review collection errors and comparable coverage before claiming improvement.</p>"+table(rows)
    volumes=[]
    old={r.get("DeviceID"):r for r in read(before,"Volumes")}
    for r in read(after,"Volumes"):
        prior=old.get(r.get("DeviceID"))
        if prior:
            try:
                if int(prior["Size"])!=int(r["Size"]): continue
                size=int(r["Size"]); before_free=int(prior["FreeSpace"]); after_free=int(r["FreeSpace"])
                if size<=0 or not (0<=before_free<=size and 0<=after_free<=size): continue
                delta=after_free-before_free
                volumes.append({"Volume":r["DeviceID"],"Free before (GiB)":f'{int(prior["FreeSpace"])/2**30:.2f}',"Free after (GiB)":f'{int(r["FreeSpace"])/2**30:.2f}',"Change (GiB)":f'{delta/2**30:+.2f}'})
            except (ValueError,KeyError,TypeError): continue
    body+="<h2>Storage capacity observations</h2><p>Changes are not necessarily attributable to maintenance.</p>"+table(volumes)
    output.parent.mkdir(parents=True,exist_ok=True)
    output.write_text(document("Before and After Assessment",organization,body,"Evidence comparison"),encoding="utf-8")
    return rows,volumes

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    sub=p.add_subparsers(dest="mode",required=True)
    q=sub.add_parser("plan"); q.add_argument("audit",type=Path)
    q=sub.add_parser("compare"); q.add_argument("before",type=Path); q.add_argument("after",type=Path)
    for q in sub.choices.values():
        q.add_argument("organization"); q.add_argument("output",type=Path)
    args=p.parse_args()
    if args.mode=="plan": plan(args.audit,args.organization,args.output)
    else: compare(args.before,args.after,args.organization,args.output)
