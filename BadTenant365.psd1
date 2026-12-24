@{
    RootModule        = 'BadTenant365.psm1'
    ModuleVersion     = '1.1.0'
    GUID              = 'b7a1f3c2-5d64-4e8a-9f20-2c9d6e4a1b00'
    Author            = 'BadTenant365'
    CompanyName       = 'BadTenant365'
    Copyright         = '(c) BadTenant365. For authorised lab/demo tenants only.'
    Description       = 'Deliberately misconfigures a Microsoft 365 CDX demo tenant across cloud-only workloads (Entra ID, Exchange Online, Defender for Office 365, SharePoint/OneDrive, Teams, Purview) for security training, red/blue-team practice and detection engineering. Scenario-driven, with per-run ledger and revert. Not for production tenants.'

    PowerShellVersion = '7.2'

    # Dependencies are intentionally NOT hard-required here so the module can be
    # imported for inspection without every workload module installed.
    # Connect-BadTenant365 verifies and loads what each requested workload needs.
    # Required at run time (see docs/SETUP.md):
    #   Microsoft.Graph.Authentication, Microsoft.Graph.Identity.SignIns,
    #   Microsoft.Graph.Identity.DirectoryManagement, Microsoft.Graph.Applications,
    #   Microsoft.Graph.Identity.Governance, Microsoft.Graph.Users, Microsoft.Graph.Groups,
    #   Microsoft.Graph.Users.Actions,
    #   ExchangeOnlineManagement, MicrosoftTeams,
    #   PnP.PowerShell (Linux/macOS, or Windows) | Microsoft.Online.SharePoint.PowerShell (Windows only)
    #   powershell-yaml (optional; a built-in fallback parser covers the catalogue)
    # RequiredModules = @()

    FunctionsToExport = @(
        'Connect-BadTenant365',
        'Initialize-BadTenant365App',
        'New-BadTenant365Company',
        'New-BadTenant365Deployment',
        'Remove-BadTenant365Deployment'
    )
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()

    PrivateData = @{
        PSData = @{
            Tags       = @('Microsoft365','Security','Lab','Entra','Purview','DetectionEngineering','RedTeam')
            ProjectUri = ''
            # Workload modules the engine connects through, by surface.
            WorkloadModules = @{
                Graph      = @('Microsoft.Graph.Authentication')
                Exchange   = @('ExchangeOnlineManagement')
                Compliance = @('ExchangeOnlineManagement')
                Teams      = @('MicrosoftTeams')
                SharePoint = @('PnP.PowerShell', 'Microsoft.Online.SharePoint.PowerShell')
            }
        }
    }
}
