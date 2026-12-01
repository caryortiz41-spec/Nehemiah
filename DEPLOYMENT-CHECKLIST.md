# Nehemiah deployment checklist
Pilot v1.0-RC2 — not approved for production

## Before testing
- [ ] Identify noncritical Windows 10 and Windows 11 test PCs.
- [ ] Confirm authorization, tested backup and available recovery method.
- [ ] Verify USB manifest; keep prior pilot intact.
- [ ] Use TEST-001 and restricted storage.

## Before client deployment
- [ ] Complete WINDOWS-TEST.md and document failures, fixes and retests.
- [ ] Obtain written client scope and authorization for inventory collection.
- [ ] Confirm client ID, approved data storage, retention and report recipients.
- [ ] Review OS support status and existing endpoint policies.
- [ ] Agree on backup provider, destination, coverage, retention and test restores separately.
- [ ] Verify remote-support installer authenticity, individual device consent, access limits and revocation plan.
- [ ] Agree on maintenance tasks and windows; verify backup and recovery before changes.
- [ ] Validate each optional scheduled task, update and repair in a separate test.
- [ ] Approve release explicitly before use on production systems.

## First client visit
- [ ] Run read-only baseline audit and review collection errors.
- [ ] Verify physical asset identity and client association.
- [ ] Produce technical and client reports; restrict technical data.
- [ ] Review findings and obtain approval for separate corrective actions.
- [ ] Re-audit after approved maintenance and record remaining risks.
- [ ] Confirm no unapproved persistent tasks, remote access or backup transfers.

## Offboarding
- [ ] Revoke remote access in provider interface and record revocation.
- [ ] Remove approved Nehemiah scheduled tasks if required.
- [ ] Transfer or retain records only under agreed retention policy.
- [ ] Confirm client-owned backup access and recovery responsibilities.
