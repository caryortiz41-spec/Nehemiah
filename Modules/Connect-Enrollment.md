# Nehemiah Connect — authorized remote support
Created by Cary Ortiz © 2026

This workflow is separate from the read-only assessment. Do not deploy until an authorized client representative approves the individual device and ongoing remote access.

1. Verify the installer against the official RustDesk release and applicable publisher signature. The existing USB installer SHA256 matches the independently published Chocolatey package test record for the stable 1.5.3 x64 EXE. This is corroboration, not direct publisher verification. Verify the official release digest and Windows Authenticode signature before execution. Use Connect Review for local evidence.
   Reference: https://gist.github.com/choco-bot/30977dcd03d00eb02e801885580f29c5
   For a newer installer, obtain its digest from a trusted independent source and use:

       powershell.exe -NoProfile -File Modules/Connect-Review.ps1 -InstallerPath "C:\Path\To\Installer.exe" -ExpectedSHA256 "<64-character verified digest>"

   Replace both placeholders. The review compares bytes and reports Authenticode status and signer; a matching digest and valid signature alone do not prove the intended publisher. Do not proceed if provenance, digest, signer or authorization is uncertain. No installer is launched by this command.
2. On the authorized Windows workstation, install through the normal visible installer with the administrator present.
3. Configure unattended access in RustDesk settings only after approval. Use a unique strong password per device, stored in an access-controlled password manager, never in Nehemiah reports, scripts or inventory.
4. Review connection permissions and limit them to the support tasks required. Keep session notifications visible.
5. Record the displayed RustDesk ID as text (including leading zeros), installed version, service state, authorization reference and connection test date.
6. Test a connection from administrator workstation with the client informed. Document the result and the procedure to disable unattended access or uninstall.
7. Revoke remote access when authorization ends.

No silent deployment, password collection, or automatic unattended access is implemented in this development release.

Use Connect-Record.ps1 on the authorized workstation to record the displayed numeric ID, approval reference and observed test status. This records operator attestation, not independent verification. Use Authorization Revoked after revocation has been performed; the record itself does not disable remote access. The administrator workstation inventory builder joins the latest enrollment record by verified UUID within the selected client folder. Never enter a password as an approval reference.
