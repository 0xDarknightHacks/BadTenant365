# ENT-20 - Standing privilege instead of PIM  [DONE - live verified 2026-12-23]
- Workload: Entra ID | write_path: Graph | licensing: Entra ID P2 (AAD_PREMIUM_P2 x1) | Checks: CIS.M365.5.3.1, 5.3.4, 5.3.5, CISA.MS.AAD.7.4-7.9, ASD.ISM-1649, MT.1030, MT.1031, DISA.V-270335, V-270255
- Unblocked 2026-12-23 (operator: licensing confirmed + discovery GET).

## Outcome
Scenarios/ENT-20-standing-privilege-instead-of-pim.ps1. For Global Administrator and Privileged Role Administrator it weakens five PIM rules via PATCH /policies/roleManagementPolicies/{id}/rules/{ruleId}, ledgered GraphResource/Modified (existing handler, no new RevertMap entry).

## Live result (operator, run-20261223-153202-780)
- Deploy: the four notification rules (Notification_Admin_EndUser_Assignment and Notification_Admin_Admin_Assignment, for both roles) were weakened (default recipients on/All -> off/Critical).
- Already vulnerable in this tenant (no-ops, nothing ledgered): Approval_EndUser_Assignment (approval already off), Expiration_Admin_Assignment and Expiration_Admin_Eligibility (isExpirationRequired already false), both roles.
- Revert: Reverted=4; read 90 s later shows all four back to defRcpt=true, level=All. Verified.
- Assumptions confirmed: level 'Critical' + default recipients off + empty list is accepted by the service.
- Not exercised live: the approval-rule write (it was already approval-off) and the expiration-rule writes.
