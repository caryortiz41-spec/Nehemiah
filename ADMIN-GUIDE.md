# Nehemiah administrator guide — v1.0-RC2 pilot
Assess. Restore. Protect. | Created by Cary Ortiz © 2026

## First use
Use a backed-up, authorized noncritical Windows 10/11 test PC. Open the newest pilot folder on the USB and double-click Launch-Nehemiah.cmd. Keep existing execution policies. Select Enter Command Center and confirm TEST-001. Do not use production client IDs during testing.

## Daily workflow
1. Dashboard: check selected client and workstation identity. Review the latest completed audit findings; unknown is not healthy.
2. Assess: run initial audit. Wait for completion; investigate any collection errors. Do not unplug the USB during activity.
3. Inventory: choose a data category and review evidence. The grid shows up to 2,000 records; raw CSVs retain the full collection.
4. Reports: open client or technical report. Share only the client edition after checking it for sensitive information.
5. Restore: select tasks and preview. Preview does not repair, delete or optimize.
6. Protect: review security, offered Windows updates and application/startup inventory. These reviews may contact configured update services.
7. Watch: review proposed schedule, backup evidence and maintenance history. Provider service presence does not establish successful backup or recovery.
8. Connect: inspect installer evidence and read enrollment instructions. Record only authorized, manually verified remote-support evidence. Never enter credentials. Actual installation, connection and revocation occur separately.
9. Compare: inspect client records; use planning.py on administrator workstation for before/after comparison.

## Import returned audit evidence
After the authorized visit, close the audit application and copy the audit folders into restricted local storage using the import utility. Use a private, access-controlled destination, not a synced or shared folder. From the source directory, run:

    .venv/bin/python import_audits.py /path/to/pilot/Clients/TEST-001 /path/to/private/Clients/TEST-001 TEST-001

Replace the example paths and client ID with the authorized client values. The importer retains incomplete audits for review, verifies copied bytes using SHA-256, skips identical imports and reports conflicts without replacing existing records. It does not delete USB records or transfer them to a remote service. Resolve conflicts before running finalization.

## Local graphical administration console
From the source directory, run:

    .venv/bin/python admin_console.py

Select the matching client profile, find or browse to the returned audit folder, then select Import + generate reports. Confirm the local import. The console uses private local storage under ~/.local/share/Nehemiah/Clients; no remote transfer is performed. Conflicts stop report generation. Use the output buttons to open the Excel inventory, report directory and audit history. Requires Linux, Tkinter and openpyxl. Keep the USB connected until import finishes.

## administrator workstation processing
For test records in the current USB release, run from the Nehemiah source directory:
    .venv/bin/python finalize.py /path/to/pilot/Clients/TEST-001 Configuration/TEST-001.json
This creates Reports and Inventory/Master-Inventory.xlsx in the selected client directory. Prefer copying records into a restricted local directory before processing; adjust the client path accordingly. Do not mix client folders. Tokenized incomplete audits are excluded, and legacy audits need both baseline HTML reports. A completion marker is not proof that every diagnostic succeeded.

## Maintenance and recovery
The GUI remains preview/review-only except for recording evidence. Experimental Apply and task registration scripts require separate authorized testing before deployment. Verify backups, recovery and maintenance windows. No forced restart is requested by Nehemiah; native update policies may still restart a computer. Do not assume a restore point substitutes for a data backup.

## Troubleshooting
If launch fails, retain the console error and check existing policy, PowerShell 5.1, USB access and package hashes. AuditContext.csv records effective administrator token status and observed domain/workgroup membership in restricted technical records. It does not request elevation or prove authorization. If a diagnostic is denied, record the limitation; repeat elevated only if authorized. If the audit is interrupted, retain the evidence and run a new audit. If a report is missing, confirm the selected client and completed audit. Protect technical files, hardware IDs and remote-support records using restricted storage.

## Backup hosting
Provider selection remains open. No destination, NAS account, cloud provider or client data transfer is configured by Nehemiah.

Use Dashboard > Verify USB package to check listed release files against the supplied SHA256 manifest. This detects accidental changes but cannot establish authenticity of an untrusted manifest.

Dashboard > Pilot readiness report lists local package checks, PowerShell version and command availability. Availability is not proof of functional compatibility. Production release remains blocked until Windows validation and authorization are completed.

The Dashboard includes the administrator guide and the current completed audit record. Closing the Command Center during an audit displays a warning; the separate audit process may continue. Keep the USB attached until the audit finishes.
