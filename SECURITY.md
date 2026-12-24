# Security and safe use

BadTenant365 **deliberately weakens** a Microsoft 365 / Entra ID tenant. That is its purpose, so it is dangerous to run in the wrong place.

## Scope: lab tenants only

- Run it **only** against a **disposable, isolated lab or demo tenant** (for example a Microsoft CDX demo tenant) that you own or are authorised to administer.
- **Never run it against a production tenant**, a tenant that holds real users or real data, or a tenant you do not control.
- Treat the lab tenant as throw-away: revert what a run added (`Remove-BadTenant365Deployment`) or discard and reprovision the tenant.

## Enforced safety boundary

Every write (deployment, company provisioning, revert) first passes a lab-tenant gate. It is enforced in code, not just documented:

- **`labTenantIds` allow-list:** nothing is written unless the connected tenant's ID is listed in the config's `labTenantIds`.
- **No-custom-domain check:** tenants with a verified custom (non-`onmicrosoft.com`) domain are refused. Override only with `allowCustomDomains`, and only if you are certain the tenant is a lab.
- **Tenant-checked revert:** a revert refuses a ledger recorded against a different tenant.

These guards reduce the chance of a mistake; they do not make the tool safe for production. A misconfigured `labTenantIds` entry defeats them.

## Credentials and secrets

- The app authenticates with a certificate. Keep `.pfx` files, `config.json` and any `credentials.csv` out of source control (they are git-ignored) and out of the module folder.
- The app registration holds powerful permissions, including `RoleManagement.ReadWrite.Directory`, so it can grant itself directory roles. Protect the machine and certificate store that hold its private key, and remove the credential when you are finished.

## Reporting a problem

If you find a flaw in the tool itself (for example a way the safety gate can be bypassed or a revert that leaves a tenant weaker than it found it), open a private report with the repository owner rather than a public issue.
