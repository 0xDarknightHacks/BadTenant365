# Licensing status: proven on this tenant vs awaiting the E5 tenant (2026-12-23)

Validation tenants: Business Premium CDX, plus ONE standalone Entra ID P2 licence, no E5 (BP); and a Microsoft 365 E5 tenant, where the six
flagged scenarios were checked afterwards on 2026-12-23 (results below; the authoritative per-scenario proof table is in `_implementation/STATUS.md`).
Source: the YAML `licensing` fields of all 76 scenarios of the catalogue as it stood then (operator scan, 2026-12-23; six of them were removed in v1.1.0).

| YAML licensing (BP / E5) | Count | Handling |
|---|---|---|
| Yes / Yes | 66 | covered by Business Premium; status unchanged |
| Yes (1 P2 user) / Yes | 3 (ENT-07, ENT-20, ENT-21) | documented to need one P2 user; the tenant has one P2 licence, so the stated requirement was met. NOT downgraded. ENT-20 live (4 of 10 rule changes; the rest already weak), ENT-21 assertion-only, ENT-07 previewed with WhatIf only (no matching policy seen, positive path never exercised) |
| No / Yes | 6 (ENT-25 parent, ENT-25A, ENT-25B, MDO-08, MDO-09, ORG-05) | needs more than Business Premium. See below |
| Verify licence / Verify licence | 1 (PUR-04) | licence never established. See below |

## Flagged at the licensing scan as "awaiting E5-tenant validation"; E5 results recorded below (the awaiting status no longer applies)
| ID | Evidence gathered on this tenant | Why it does not count as proven |
|---|---|---|
| ENT-25A | live deploy + exact revert (run-20261223-154219-334): catalog, group and resource request created, then removed. **E5 tenant: VERIFIED 2026-12-23 (run-20261223-183303-752), same behaviour, clean revert. Upgraded.** | ran on BP only thanks to the single P2 licence; now also proven on E5 |
| ENT-25B | same run, plus a direct member added and removed. **E5 tenant: VERIFIED 2026-12-23 (run-20261223-183733-626), same behaviour, clean revert. Upgraded.** | ran on BP only thanks to the single P2 licence; now also proven on E5 |
| MDO-08 | live deploy + exact revert (Safe Documents settings accepted and restored). **E5 tenant: VERIFIED 2026-12-23 (run-20261223-184337-171): read-back of both values, exact revert; the service warned the feature is E5-only. Upgraded.** | on BP the effect was unlicensed; now proven on E5 |
| MDO-09 | assertion-only; could not verify priority-account tags (Get-UserTag not available). **E5 tenant 2026-12-23 (runs 184848-029, 185145-516): Strict preset read works and found it ENABLED (left unchanged); priority-account tags still unreadable (no Get-UserTag, no Get-User -IsVIP, no VIP filter in the app-only session). PARTLY verified, not upgraded fully.** | tag check needs the Defender portal |
| ORG-05 | live run found Customer Lockbox already off (no-op). **E5 tenant 2026-12-23 (WhatIf run-20261223-185340-634): also already off - confirmed no-op on both tenants.** | the write path was never exercised on either tenant |
| PUR-04 | assertion-only; tenant has a Copilot DLP policy in test mode, no retention. **E5 tenant 2026-12-23 (run-20261223-185512-501): same Copilot DLP policy in test mode; 6 enforcing retention policies exist but none covers Copilot; verdict identical. Verified.** | confirmed on both tenants |

ENT-25 (parent) is a no-op that points to its splits, so it carries no status of its own. ENT-25C needs only Business Premium
(YAML Yes / Yes) and stays verified.

## Counts after the E5 pass (see the proof table in STATUS.md for the full per-scenario view)
69 working scenarios = 63 not licence-flagged (this includes ENT-07, ENT-20, ENT-21 under their documented 1-P2 requirement and ENT-13 as a documented tenant limitation)
+ 6 that were flagged for E5 validation. After the E5 pass: ENT-25A, ENT-25B and MDO-08 are proven on both tenants; ORG-05 and PUR-04 are confirmed on both
(no-op and assertion; ORG-05's write path was never exercised); MDO-09 is partly verified (priority-account tags cannot be read from automation).
PUR-04's YAML licensing fields were set to Yes / Yes because the assertion ran on both tenants; which licence the Copilot DLP policy itself needs was not established.
