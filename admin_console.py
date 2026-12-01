"""Local administration console. No network transfers or workstation changes."""
import json
import os
import queue
import stat
import subprocess
import threading
import tkinter as tk
from tkinter import ttk, filedialog, messagebox
from pathlib import Path
from import_audits import CLIENT_ID, import_audits
from finalize import finalize

ROOT = Path(__file__).resolve().parent
STORE = Path.home() / ".local/share/Nehemiah/Clients"

def profiles(folder):
    result = {}
    for path in sorted(folder.glob("*.json")):
        if path.is_symlink() or not path.is_file():
            continue
        try:
            profile = json.loads(path.read_text(encoding="utf-8-sig"))
            if CLIENT_ID.fullmatch(path.stem) and profile.get("client_id") == path.stem:
                result[path.stem] = profile
        except (OSError, ValueError, AttributeError):
            continue
    return result

def private_client(store, client):
    if not CLIENT_ID.fullmatch(client):
        raise ValueError("Invalid client ID")
    store = store.absolute()
    target = store / client
    for path in (target, *target.parents):
        if path.is_symlink():
            raise ValueError("Symlink in private storage path")
    # Existing directories must already be private; never silently change permissions.
    for path in (store.parent, store, target):
        path.mkdir(mode=0o700, parents=True, exist_ok=True)
        info = path.stat()
        if info.st_uid != os.getuid() or stat.S_IMODE(info.st_mode) & 0o077:
            raise ValueError("Private storage must be owned by you with permissions 0700")
    return target

def discover(client, roots):
    """Offer candidate folders, never import automatically."""
    found = []
    for root in roots:
        if not root.is_dir() or root.is_symlink():
            continue
        for pilot in (root, *sorted(root.glob("Pilot-*"))):
            source = pilot / "Clients" / client
            if (source / "Audit-Baselines").is_dir() and not any(p.is_symlink() for p in (pilot, source.parent, source, source / "Audit-Baselines")):
                found.append(source)
    return found

def process(source, store, profile):
    client = profile["client_id"]
    destination = private_client(store, client)
    counts = import_audits(source, destination, client)
    if counts["conflicts"]:
        return counts, None
    return counts, finalize(destination, profile)

class Console:
    def __init__(self, window):
        self.window = window
        self.configs = profiles(ROOT / "Configuration")
        self.events = queue.Queue()
        self.busy = False
        self.client = tk.StringVar(value="TEST-001" if "TEST-001" in self.configs else next(iter(self.configs), ""))
        self.source = tk.StringVar()
        self.status = tk.StringVar(value="Select a client and returned audit folder.")
        window.title("NEHEMIAH | Administration Console")
        window.geometry("840x560")
        window.minsize(720, 500)
        window.configure(bg="#101b2a")
        style = ttk.Style(window)
        style.theme_use("clam")
        style.configure("TFrame", background="#101b2a")
        style.configure("TLabel", background="#101b2a", foreground="#e9edf2", font=("Sans", 11))
        style.configure("Title.TLabel", foreground="#d6ad60", font=("Sans", 26, "bold"))
        style.configure("TButton", padding=9)
        body = ttk.Frame(window, padding=24)
        body.pack(fill="both", expand=True)
        ttk.Label(body, text="NEHEMIAH", style="Title.TLabel").pack(anchor="w")
        ttk.Label(body, text="Administration Console | Assess. Restore. Protect.").pack(anchor="w", pady=(0,20))
        ttk.Label(body, text="Client profile").pack(anchor="w")
        self.selector = ttk.Combobox(body, textvariable=self.client, values=list(self.configs), state="readonly")
        self.selector.pack(fill="x")
        self.selector.bind("<<ComboboxSelected>>", self.changed)
        self.org = ttk.Label(body, text="")
        self.org.pack(anchor="w", pady=(4,12))
        ttk.Label(body, text="Returned client audit folder (read-only source)").pack(anchor="w")
        self.entry = ttk.Entry(body, textvariable=self.source)
        self.entry.pack(fill="x")
        actions = ttk.Frame(body)
        actions.pack(fill="x", pady=10)
        self.buttons = []
        for label, action in (("Find USB audits", self.find), ("Browse", self.browse), ("Import + generate reports", self.run)):
            button = ttk.Button(actions, text=label, command=action)
            button.pack(side="left", padx=(0,8))
            self.buttons.append(button)
        outputs = ttk.Frame(body)
        outputs.pack(fill="x", pady=8)
        for label, relative in (("Open Excel inventory", "Inventory/Master-Inventory.xlsx"), ("Open report folder", "Reports"), ("Open audit history", "Audit-Baselines")):
            button = ttk.Button(outputs, text=label, command=lambda rel=relative: self.open_result(rel))
            button.pack(side="left", padx=(0,8))
            self.buttons.append(button)
        ttk.Separator(body).pack(fill="x", pady=12)
        ttk.Label(body, textvariable=self.status, wraplength=720).pack(anchor="w", fill="x")
        ttk.Label(body, text="Local processing only. No client records are uploaded.").pack(side="bottom", anchor="w")
        ttk.Label(body, text="Created by Cary Ortiz © 2026").pack(side="bottom", anchor="e")
        self.changed()
        window.protocol("WM_DELETE_WINDOW", self.close)
        window.after(100, self.poll)

    def changed(self, event=None):
        self.source.set("")
        self.org.configure(text=self.configs.get(self.client.get(), {}).get("organization", "No client profile"))

    def find(self):
        user = os.environ.get("USER", "")
        roots = []
        if user:
            for base in (Path("/media") / user, Path("/run/media") / user):
                if base.is_dir():
                    roots.extend(p for p in base.iterdir() if p.is_dir())
        candidates = discover(self.client.get(), roots)
        if len(candidates) == 1:
            self.source.set(str(candidates[0]))
            self.status.set("Candidate found. Confirm the source before importing.")
        elif candidates:
            self.status.set("Multiple audit folders found. Browse to the correct one.")
            self.browse(str(candidates[0]))
        else:
            self.status.set("No matching returned audits found. Browse to a client folder.")

    def browse(self, initial=None):
        path = filedialog.askdirectory(initialdir=initial or str(Path.home()), mustexist=True)
        if path:
            self.source.set(path)

    def run(self):
        if self.busy:
            return
        profile = self.configs.get(self.client.get())
        if not profile or not self.source.get():
            self.status.set("Select a valid client and source folder first.")
            return
        source = Path(self.source.get())
        if not messagebox.askyesno("Confirm local import", f"Import authorized audit evidence for {self.client.get()} from the selected folder into private local storage?"):
            return
        self.busy = True
        for widget in (*self.buttons, self.selector, self.entry):
            widget.configure(state="disabled")
        self.status.set("Importing and verifying evidence; generating reports...")
        def worker():
            try:
                self.events.put(("ok", process(source, STORE, profile)))
            except Exception as exc:
                self.events.put(("error", str(exc)))
        threading.Thread(target=worker, daemon=False).start()

    def poll(self):
        try:
            kind, value = self.events.get_nowait()
        except queue.Empty:
            pass
        else:
            self.busy = False
            for widget in (*self.buttons, self.entry):
                widget.configure(state="normal")
            self.selector.configure(state="readonly")
            if kind == "error":
                self.status.set("Processing stopped: " + value)
            else:
                counts, results = value
                text = "; ".join(f"{k}: {v}" for k,v in counts.items())
                self.status.set(text + (f"; {results[0]*2} reports, {results[1]} assets." if results else "; resolve conflicts before generating reports."))
        self.window.after(100, self.poll)

    def open_result(self, relative):
        client = self.client.get()
        if client not in self.configs:
            return
        path = STORE / client / relative
        if not path.exists() or any(p.is_symlink() for p in (path, *path.parents)):
            self.status.set("No safe result found. Import and generate reports first.")
            return
        try:
            subprocess.Popen(["xdg-open", str(path)])
        except OSError as exc:
            self.status.set(str(exc))

    def close(self):
        if self.busy:
            self.status.set("Processing is running. Wait for it to finish before closing.")
        else:
            self.window.destroy()

if __name__ == "__main__":
    root = tk.Tk()
    Console(root)
    root.mainloop()
