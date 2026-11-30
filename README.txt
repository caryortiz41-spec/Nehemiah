NEHEMIAH | Assess. Restore. Protect.
Created by Cary Ortiz (c) 2026
v1.0-RC1 Windows test candidate. Not approved for production.
Start with PILOT-README.txt, ADMIN-GUIDE.md, DEPLOYMENT-CHECKLIST.md and WINDOWS-TEST.md.
Windows: open Launch-Nehemiah.cmd on an authorized noncritical test PC. TEST-001 is the default client. Audit outputs are collected under the current pilot folder's Clients/<client>/Audit-Baselines.
administrator workstation: use finalize.py with the matching client folder and profile; see ADMIN-GUIDE.md.
Technical reports and inventory are restricted. Never record passwords. Backup hosting remains undecided.
Tests: .venv/bin/python -m unittest discover -s tests -v
PowerShell parser and synthetic findings tests: pwsh -NoProfile -File tests/Validate-PowerShell.ps1 (source repository).
