function Connect-BadTenant365 {
    <#
    .SYNOPSIS
        Connects to the requested Microsoft 365 workloads using a single app
        registration + certificate (app-only), and records connection state.

    .DESCRIPTION
        One certificate authenticates every surface. Each workload still needs its
        own application permission + directory role granted to that app (see
        docs/SETUP.md). Client secrets are NOT supported, because Exchange Online,
        Security & Compliance and SharePoint require certificate-based app-only auth.

        Settings are read from -ConfigPath (JSON) and may be overridden by parameters.

    .PARAMETER ConfigPath
        Path to a badtenant365.config.json (see config/badtenant365.config.example.json).

    .PARAMETER Workload
        Which surfaces to connect. Default: all. Valid: Graph, Exchange, Compliance,
        Teams, SharePoint.

    .EXAMPLE
        Connect-BadTenant365 -ConfigPath .\config\badtenant365.config.json
    #>
    [CmdletBinding()]
    param(
        [string] $ConfigPath,

        [string] $TenantId,
        [string] $ClientId,
        [string] $CertificateThumbprint,
        [string] $Organization,          # e.g. contoso.onmicrosoft.com
        [string] $SharePointAdminUrl,    # e.g. https://contoso-admin.sharepoint.com
        [ValidateSet('SPO','PnP')]
        [string] $SharePointModule = 'SPO',

        [ValidateSet('Graph','Exchange','Compliance','Teams','SharePoint')]
        [string[]] $Workload = @('Graph','Exchange','Compliance','Teams','SharePoint')
    )

    # ---- Load config ----
    $cfg = @{}
    if ($ConfigPath) {
        if (-not (Test-Path $ConfigPath)) { throw "Config not found: $ConfigPath" }
        $cfg = Get-Content -Path $ConfigPath -Raw | ConvertFrom-Json
    }

    $TenantId              = if ($TenantId)              { $TenantId }              else { $cfg.tenantId }
    $ClientId              = if ($ClientId)              { $ClientId }              else { $cfg.clientId }
    $CertificateThumbprint = if ($CertificateThumbprint) { $CertificateThumbprint } else { $cfg.certificateThumbprint }
    $Organization          = if ($Organization)          { $Organization }          else { $cfg.organization }
    $SharePointAdminUrl    = if ($SharePointAdminUrl)    { $SharePointAdminUrl }    else { $cfg.sharePointAdminUrl }
    # Explicit parameters always win over config values.
    if ($cfg.sharePointModule -and -not $PSBoundParameters.ContainsKey('SharePointModule')) { $SharePointModule = $cfg.sharePointModule }
    if ($cfg.workloads        -and -not $PSBoundParameters.ContainsKey('Workload'))         { $Workload         = @($cfg.workloads) }

    foreach ($req in 'TenantId','ClientId','CertificateThumbprint') {
        if (-not (Get-Variable $req -ValueOnly)) { throw "Missing required setting: $req (set it in config or as a parameter)." }
    }

    $script:BtConfig = [pscustomobject]@{
        tenantId              = $TenantId
        clientId              = $ClientId
        certificateThumbprint = $CertificateThumbprint
        organization          = $Organization
        sharePointAdminUrl    = $SharePointAdminUrl
        sharePointModule      = $SharePointModule
        outputRoot            = if ($cfg.outputRoot) { $cfg.outputRoot } else { (Join-Path (Get-Location) 'BadTenant365-output') }
        licensePlan           = $cfg.licensePlan
        labTenantIds          = @($cfg.labTenantIds)
        allowCustomDomains    = [bool]$cfg.allowCustomDomains
        usageLocation         = $cfg.usageLocation
        licenseSkuPartNumber  = $cfg.licenseSkuPartNumber
    }
    $script:BtConnections = @{}

    # Resolve the certificate object once. On Linux/macOS the -CertificateThumbprint
    # parameters of Connect-ExchangeOnline / Connect-IPPSSession do not exist, and
    # Connect-MicrosoftTeams only looks in LocalMachine (unsupported on Unix), so those
    # modules must be given the X509Certificate2 object via -Certificate instead.
    $cert = $null
    # NOTE: the Cert: PSDrive does not exist on Linux/macOS, so use the X509Store API directly.
    foreach ($loc in 'CurrentUser','LocalMachine') {
        $store = $null
        try {
            $store = [System.Security.Cryptography.X509Certificates.X509Store]::new('My', $loc)
            $store.Open('ReadOnly')
            $cert = $store.Certificates | Where-Object { $_.Thumbprint -eq $CertificateThumbprint -and $_.HasPrivateKey } | Select-Object -First 1
        } catch { }
        finally { if ($store) { $store.Close() } }
        if ($cert) { break }
    }
    if (-not $cert) {
        $needsCert = $Workload | Where-Object { $_ -in 'Exchange','Compliance','Teams','SharePoint' }
        if ($needsCert) { Write-BtLog "No certificate with private key and thumbprint $CertificateThumbprint found in CurrentUser\My or LocalMachine\My; Exchange/Compliance/Teams/SharePoint connections will fail." 'WARN' }
    }
    $onWindows = ($IsWindows -or $null -eq $IsWindows)

    # Several of these modules ship conflicting copies of Microsoft.Identity.Client and the
    # SharePoint client assemblies, and .NET cannot unload an assembly once bound. Connect in
    # an order that avoids the clash: Exchange/S&C first, SharePoint-flavoured modules last.
    $order = 'Exchange','Compliance','Teams','Graph','SharePoint'
    $Workload = @($order | Where-Object { $_ -in $Workload })

    Write-BtLog "Connecting to workloads: $($Workload -join ', ')" 'STEP'

    foreach ($w in $Workload) {
        try {
            switch ($w) {
                'Graph' {
                    Import-Module Microsoft.Graph.Authentication -ErrorAction Stop
                    Connect-MgGraph -ClientId $ClientId -TenantId $TenantId -CertificateThumbprint $CertificateThumbprint -NoWelcome -ErrorAction Stop
                    $script:BtConnections['Graph'] = $true
                    Write-BtLog 'Graph connected (app-only).' 'OK'
                }
                'Exchange' {
                    if (-not $cert) { throw 'Certificate not found in the local store.' }
                    Import-Module ExchangeOnlineManagement -ErrorAction Stop
                    if (-not $Organization) { throw 'Organization is required for Exchange Online.' }
                    Connect-ExchangeOnline -AppId $ClientId -Certificate $cert -Organization $Organization -ShowBanner:$false -ErrorAction Stop
                    $script:BtConnections['Exchange'] = $true
                    Write-BtLog 'Exchange Online connected (app-only).' 'OK'
                }
                'Compliance' {
                    if (-not $cert) { throw 'Certificate not found in the local store.' }
                    Import-Module ExchangeOnlineManagement -ErrorAction Stop
                    if (-not $Organization) { throw 'Organization is required for Security & Compliance.' }
                    Connect-IPPSSession -AppId $ClientId -Certificate $cert -Organization $Organization -ErrorAction Stop
                    $script:BtConnections['Compliance'] = $true
                    Write-BtLog 'Security & Compliance connected (app-only).' 'OK'
                }
                'Teams' {
                    if (-not $cert) { throw 'Certificate not found in the local store.' }
                    Import-Module MicrosoftTeams -ErrorAction Stop
                    Connect-MicrosoftTeams -ApplicationId $ClientId -TenantId $TenantId -Certificate $cert -ErrorAction Stop | Out-Null
                    $script:BtConnections['Teams'] = $true
                    Write-BtLog 'Teams connected (app-only).' 'OK'
                }
                'SharePoint' {
                    if (-not $SharePointAdminUrl) { throw 'SharePointAdminUrl is required for SharePoint.' }
                    if ($SharePointModule -eq 'SPO' -and -not $onWindows) {
                        Write-BtLog "Microsoft.Online.SharePoint.PowerShell has no app-only certificate auth and does not run on non-Windows hosts; using PnP.PowerShell instead." 'WARN'
                        $SharePointModule = 'PnP'
                    }
                    if ($SharePointModule -eq 'PnP') {
                        if (-not $cert) { throw 'Certificate not found in the local store.' }
                        if (-not (Get-Module -ListAvailable PnP.PowerShell)) { throw 'PnP.PowerShell is not installed. Run: Install-Module PnP.PowerShell -Scope CurrentUser' }
                        Import-Module PnP.PowerShell -ErrorAction Stop
                        $tenant = if ($Organization) { $Organization } else { $TenantId }
                        if ($onWindows) {
                            Connect-PnPOnline -Url $SharePointAdminUrl -ClientId $ClientId -Thumbprint $CertificateThumbprint -Tenant $tenant -ErrorAction Stop
                        }
                        else {
                            # Thumbprint lookup is Windows-only in PnP; pass the key material directly.
                            # PnP rejects an empty password, so wrap the key in a throw-away in-memory one.
                            $tmpPw  = [Guid]::NewGuid().ToString('N')
                            $b64    = [Convert]::ToBase64String($cert.Export('Pfx', $tmpPw))
                            Connect-PnPOnline -Url $SharePointAdminUrl -ClientId $ClientId -CertificateBase64Encoded $b64 `
                                -CertificatePassword (ConvertTo-SecureString $tmpPw -AsPlainText -Force) -Tenant $tenant -ErrorAction Stop
                        }
                    }
                    else {
                        if (-not $cert) { throw 'Certificate not found in the local store.' }
                        Import-Module Microsoft.Online.SharePoint.PowerShell -ErrorAction Stop
                        if (-not (Get-Command Connect-SPOService).Parameters.ContainsKey('Certificate')) {
                            throw 'This Microsoft.Online.SharePoint.PowerShell build has no app-only certificate sign-in. Update the module (Update-Module Microsoft.Online.SharePoint.PowerShell) or set sharePointModule to PnP.'
                        }
                        # App-only with the certificate object (AuthenticationCertificate parameter set).
                        Connect-SPOService -Url $SharePointAdminUrl -ClientId $ClientId -TenantId $TenantId -Certificate $cert -ErrorAction Stop
                    }
                    $script:BtSharePointFlavor = $SharePointModule
                    $script:BtConnections['SharePoint'] = $true
                    Write-BtLog 'SharePoint connected (app-only).' 'OK'
                }
            }
        }
        catch {
            Write-BtLog "Failed to connect '$w': $_" 'ERROR'
        }
    }

    Write-BtLog "Connected surfaces: $(( $script:BtConnections.Keys | Sort-Object ) -join ', ')" 'STEP'
    [pscustomobject]$script:BtConnections
}
