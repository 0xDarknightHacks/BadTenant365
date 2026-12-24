# MDO-03 - Outbound spam limits and alerts off  [DONE - implemented, not yet verified live]

## Outcome
- File: Scenarios/MDO-03-outbound-spam-limits-and-alerts-off.ps1. Default outbound policy: recipient limits 10000 (ext/int/day), ActionWhenThresholdReached Alert, NotifyOutboundSpam off, BccSuspiciousOutboundMail off, AutoForwardingMode On.
- Existing ObjectType/handler `HostedOutboundSpamFilterPolicy:Modified`. No RevertMap change.
- Verify live: property names; AutoForwardingMode value 'On'.
