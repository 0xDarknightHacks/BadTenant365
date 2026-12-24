<#
    Scenario ENT-18 - Weak password protection
    Workload   : Entra ID
    Write path : Graph (groupSettings - 'Password Rule Settings')
    Risk       : High    Status: Ready
    Licensing  : Business Premium=Yes; E5=Yes
    Vulnerable state:
      No custom banned list, high lockout threshold, short lockout, expiry on.
    Source checks: CIS.M365.5.2.3.2, 5.2.3.8, 5.2.3.9, 1.3.1, CISA.MS.AAD.6.1, EIDSCA.PR01-PR03, PR05, PR06, AP01, ASD.ISM-1403,
                   DISA.V-270208, V-270475, V-267355, V-270239

    Approach: on the tenant directory setting 'Password Rule Settings' (template
    5cf42378-d67d-4f36-ba46-e8b86229381d) set EnableBannedPasswordCheck=false, BannedPasswordList='',
    LockoutThreshold=50, LockoutDurationInSeconds=10. If the setting does not exist it is created (ledgered
    Created; revert deletes it); if it exists its original values are ledgered and PATCHed back on revert.
    "Password expiry on" is already the Entra default (90 days), so nothing is written for it.

    Assumptions to verify live: the template id and value names; that 50 and 10 are accepted ranges for
    LockoutThreshold / LockoutDurationInSeconds; that creating the setting with only these four values is
    accepted. Failures are reported with the Graph error.
    Graph permission: Directory.ReadWrite.All.
#>
function Deploy-BtENT18 {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Context)

    Set-BtDirectorySetting -Context $Context -ScenarioId 'ENT-18' -DisplayName 'Password Rule Settings' `
        -TemplateId '5cf42378-d67d-4f36-ba46-e8b86229381d' `
        -Desired @{
            EnableBannedPasswordCheck = 'false'
            BannedPasswordList        = ''
            LockoutThreshold          = '50'
            LockoutDurationInSeconds  = '10'
            # Live run: creating the setting failed with "expected property 'BannedPasswordCheckOnPremisesMode' ...
            # was not provided" - every value defined by the template must be supplied. These two keep their defaults.
            BannedPasswordCheckOnPremisesMode = 'Audit'
            EnableBannedPasswordCheckOnPremises = 'true'
        }
}
