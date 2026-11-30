# NEHEMIAH — Windows pilot validation
Assess. Restore. Protect. | Created by Cary Ortiz © 2026

Development candidate only. Do not run on production client computers until the pilot passes. Use a backed-up noncritical Windows 10 or 11 computer and an authorized administrator account.

## Audit pilot
- [ ] Verify package hashes using the supplied manifest.
- [ ] Open Launch-Nehemiah.cmd under the existing Windows execution policy; do not disable security policy.
- [ ] Confirm dashboard opens and client ID is correct (use TEST-001 for test data).
- [ ] Run audit without elevation and review missing/denied evidence.
- [ ] Repeat in an authorized elevated session and compare coverage.
- [ ] Confirm no settings, services, registry, software, scheduled tasks or user files were changed.
- [ ] Verify hardware serial, UUID, OS build, memory, storage and software versions against Windows.
- [ ] Confirm all audit CSVs and both initial HTML reports are readable.
- [ ] Check that unknown diagnostics are not reported as healthy.
- [ ] Check paths with spaces, non-English data, absent Defender, unavailable TPM, and no restore points.

## Review modules
- [ ] Restore Preview only: confirm no files deleted and no restore points created.
- [ ] Protect Review only: confirm no scans, updates or configuration changes.
- [ ] Updates: verify offered software updates against configured Windows Update service, WinGet availability and restart status. Confirm no downloads or installations requested.
- [ ] Watch: confirm proposal output and no scheduled tasks installed.
- [ ] Connect: confirm guide opens; no remote software installed.

## administrator workstation processing
- [ ] Copy test audit records to a restricted local directory.
- [ ] Run finalize.py with matching test client profile.
- [ ] Verify both reports and Excel inventory.
- [ ] Repeat audit and confirm deduplication and chronology.
- [ ] Confirm RustDesk IDs stay out of client reports and no passwords are collected.

## Later, separate authorized maintenance pilot
- [ ] Confirm backup and recovery, approved tasks and maintenance window.
- [ ] Test each Restore and Protect Apply action individually.
- [ ] Validate logs and before/after evidence.
- [ ] Verify RustDesk installer authenticity and obtain device-specific authorization before deployment; test visible remote support and revocation.
- [ ] Record all failures and retest after fixes.

Release gate: all relevant checks passed on both Windows 10 and Windows 11; unresolved limitations documented.

## Separate approved Windows update pilot
- [ ] Confirm maintenance window, client approval, tested backup and recovery readiness.
- [ ] Review exact offered update ID, revision, title, license and restart behavior.
- [ ] Run Install-ApprovedUpdate.ps1 in its default Preview mode; confirm no installation.
- [ ] Test stale revision, missing approval, missing recovery reference, non-admin session and pending restart; confirm refusal.
- [ ] On a noncritical test workstation only, test one approved update in Apply mode with confirmation; review per-update result and re-audit.
- [ ] Confirm no reboot is initiated by Nehemiah; Windows-managed restart policies still apply.
- [ ] WinGet installation is implemented in a separate experimental utility. Do not enable GUI installation until validation passes.

## Application maintenance pilot
- [ ] Review startup inventory against Task Manager; coverage is not exhaustive.
- [ ] Review WinGet offers in the authorized user session; source metadata may refresh.
- [ ] Verify missing WinGet and unaccepted source agreements produce unverified status.
- [ ] Preview one exact package ID, source and version; check publisher and installer metadata.
- [ ] On an authorized noncritical PC only, test approved single-package upgrade and independently verify installed version.
- [ ] Check missing approval/recovery references, unavailable versions and failed installer behavior.
- [ ] Do not expose application installation in GUI until validated.

## Separate restore point scheduling pilot
- [ ] Preview fixed task definition; no changes.
- [ ] Verify System Protection and tested backup; record approval and recovery references.
- [ ] On an authorized test PC, register schedule and confirm every two days at 02:00 local time.
- [ ] Confirm SYSTEM task uses only the fixed inline action, never a removable-drive script.
- [ ] Test first execution; inspect Task Scheduler result and actual matching restore point.
- [ ] Test existing-name collision and removal of matching definition only.
- [ ] Confirm review mode never registers or removes tasks.
- [ ] Verify behavior when asleep, on battery, or System Protection is disabled.

## Defender scheduling and maintenance history
- [ ] Preview Defender schedule; confirm no task registration.
- [ ] Verify active Defender provider and review native schedule overlap before approved registration.
- [ ] Test daily execution, task exit status and Defender scan history on noncritical PC.
- [ ] Verify passive or unavailable Defender fails safely; do not change provider settings.
- [ ] Verify removal only of matching Nehemiah task.
- [ ] Consolidate maintenance logs; verify evidence filenames and failed/skipped states remain visible.
- [ ] Backup verification remains provider-specific and is not automated.

## Connect review pilot
- [ ] Check USB installer hash and Authenticode status; compare with official stable release.
- [ ] Verify mismatch is reported; no installer or remote session is launched.
- [ ] Compare installed version and service state against Windows and RustDesk.
- [ ] Verify no credentials or RustDesk configuration files are collected.
- [ ] Record displayed ID and authorization manually before any remote support.

## Enrollment and backup review
- [ ] Verify enrollment form rejects unchecked attestation and invalid ID/approval fields.
- [ ] Record authorized sample ID, verify UUID association and Excel leading zeros.
- [ ] Record revocation after actual revocation; verify no remote settings are changed by recording.
- [ ] Review Synology and Windows Backup evidence; verify absent services and inaccessible events are not treated as success.
- [ ] Confirm provider-side last successful job and test restoration separately.
