function Initialize-BadTenant365App {
    <#
    .SYNOPSIS
        One-time onboarding helper: creates the self-signed certificate and prints the
        exact app permissions + directory roles to grant the BadTenant365 app registration.

    .DESCRIPTION
        Run this once per machine/tenant before Connect-BadTenant365. It:
          1. Creates a self-signed certificate (exportable, non-CNG) in the current
             user store and exports the public key (.cer) to upload to the app.
          2. Prints the Microsoft Graph application permissions, the Office 365 /
             EOP / SharePoint permissions, and the Entra directory roles the app
             needs, so you can grant + admin-consent them in the portal.
          3. Optionally (-CreateAppRegistration, requires an interactive Graph sign-in
             as Global Administrator already established) registers the app and uploads
             the certificate public key.

        Certificate-based auth is mandatory: Exchange Online, Security & Compliance and
        SharePoint do not support client-secret app-only auth.

    .PARAMETER CertSubject
        Certificate subject/CN. Default 'CN=BadTenant365'.

    .PARAMETER ExportPath
        Folder to export the .cer (and .pfx if -ExportPfx) into. Default: current dir.

    .PARAMETER CreateAppRegistration
        If set and an interactive Graph session (Application.ReadWrite.All) exists,
        registers the app and uploads the certificate.
    #>
    [CmdletBinding()]
    param(
        [string] $CertSubject = 'CN=BadTenant365',
        [string] $ExportPath  = (Get-Location).Path,
        [int]    $ValidityDays = 365,
        [switch] $ExportPfx,
        [switch] $CreateAppRegistration,
        [string] $AppName = 'BadTenant365'
    )

    $cerPath = Join-Path $ExportPath 'BadTenant365.cer'

    if ($IsWindows -or $null -eq $IsWindows) {
        # Windows (or Windows PowerShell where $IsWindows is undefined)
        Write-BtLog "Creating self-signed certificate '$CertSubject' (CSP key provider, non-CNG)..." 'STEP'
        $cert = New-SelfSignedCertificate -Subject $CertSubject `
            -CertStoreLocation 'Cert:\CurrentUser\My' `
            -KeyExportPolicy Exportable -KeySpec Signature `
            -KeyLength 2048 -KeyAlgorithm RSA -HashAlgorithm SHA256 `
            -Provider 'Microsoft Enhanced RSA and AES Cryptographic Provider' `
            -NotAfter (Get-Date).AddDays($ValidityDays)
        Export-Certificate -Cert $cert -FilePath $cerPath | Out-Null
        if ($ExportPfx) {
            $pfxPath = Join-Path $ExportPath 'BadTenant365.pfx'
            $pw = Read-Host -AsSecureString -Prompt 'PFX export password'
            Export-PfxCertificate -Cert $cert -FilePath $pfxPath -Password $pw | Out-Null
            Write-BtLog "Exported PFX: $pfxPath" 'OK'
        }
        Write-BtLog "Certificate thumbprint: $($cert.Thumbprint)" 'OK'
        Write-BtLog "Public key exported: $cerPath" 'OK'
        Write-BtLog "Put this thumbprint in your config as 'certificateThumbprint'." 'INFO'
        $thumb = $cert.Thumbprint
    }
    else {
        # Non-Windows: New-SelfSignedCertificate does not exist, so build the cert with .NET.
        Write-BtLog "Non-Windows host detected. Creating self-signed certificate '$CertSubject' via .NET..." 'STEP'
        $rsa = [System.Security.Cryptography.RSA]::Create(2048)
        $req = [System.Security.Cryptography.X509Certificates.CertificateRequest]::new(
            $CertSubject, $rsa,
            [System.Security.Cryptography.HashAlgorithmName]::SHA256,
            [System.Security.Cryptography.RSASignaturePadding]::Pkcs1)
        $req.CertificateExtensions.Add(
            [System.Security.Cryptography.X509Certificates.X509KeyUsageExtension]::new(
                [System.Security.Cryptography.X509Certificates.X509KeyUsageFlags]::DigitalSignature, $false))
        $cert = $req.CreateSelfSigned([DateTimeOffset]::UtcNow.AddMinutes(-5), [DateTimeOffset]::UtcNow.AddDays($ValidityDays))

        # Public key (.cer, DER) for upload to the app registration
        [System.IO.File]::WriteAllBytes($cerPath, $cert.Export([System.Security.Cryptography.X509Certificates.X509ContentType]::Cert))
        Write-BtLog "Public key exported: $cerPath" 'OK'

        # Private key must be resolvable by thumbprint for Connect-BadTenant365 -> import to CurrentUser\My
        $store = [System.Security.Cryptography.X509Certificates.X509Store]::new('My', 'CurrentUser')
        $store.Open('ReadWrite'); $store.Add($cert); $store.Close()
        Write-BtLog 'Certificate (with private key) added to the CurrentUser\My store.' 'OK'

        if ($ExportPfx) {
            $pfxPath = Join-Path $ExportPath 'BadTenant365.pfx'
            $pw = Read-Host -AsSecureString -Prompt 'PFX export password'
            $pwPlain = [System.Net.NetworkCredential]::new('', $pw).Password
            [System.IO.File]::WriteAllBytes($pfxPath, $cert.Export([System.Security.Cryptography.X509Certificates.X509ContentType]::Pfx, $pwPlain))
            chmod 600 $pfxPath 2>$null
            Write-BtLog "Exported PFX: $pfxPath (mode 600). Keep it out of source control." 'OK'
        }
        # .NET keeps the store's private keys as unencrypted PFX files under
        # ~/.dotnet/corefx/cryptography/x509stores; restrict that tree to this user.
        $storeRoot = Join-Path $HOME '.dotnet/corefx/cryptography/x509stores'
        if (Test-Path $storeRoot) {
            chmod 700 $storeRoot 2>$null
            Get-ChildItem $storeRoot -Directory | ForEach-Object { chmod 700 $_.FullName 2>$null }
            Get-ChildItem $storeRoot -Recurse -File | ForEach-Object { chmod 600 $_.FullName 2>$null }
            Write-BtLog "Restricted $storeRoot to the current user (private keys are stored there unencrypted)." 'INFO'
        }
        Write-BtLog "Certificate thumbprint: $($cert.Thumbprint)" 'OK'
        Write-BtLog "Put this thumbprint in your config as 'certificateThumbprint'." 'INFO'
        $thumb = $cert.Thumbprint
    }

    # ---- Permission / role checklist ----
    Write-Host ''
    Write-BtLog 'Grant these to the app registration, then click "Grant admin consent":' 'STEP'
    Write-Host @"
  Microsoft Graph (Application permissions):
    Policy.Read.All, Policy.ReadWrite.ConditionalAccess,
    Policy.ReadWrite.AuthenticationMethod, Policy.ReadWrite.Authorization,
    Policy.ReadWrite.ConsentRequest (ENT-13 admin consent workflow),
    Policy.ReadWrite.DeviceConfiguration (ENT-15 device registration policy),
    Policy.ReadWrite.CrossTenantAccess (ENT-27), AppRoleAssignment.ReadWrite.All (ENT-23),
    AccessReview.Read.All (ENT-21),
    Organization.Read.All, Application.ReadWrite.All, Group.ReadWrite.All,
    User.ReadWrite.All, RoleManagement.ReadWrite.Directory,
    EntitlementManagement.ReadWrite.All, Directory.ReadWrite.All
      - Policy.Read.All is required together with Policy.ReadWrite.ConditionalAccess
        to read/update Conditional Access policies (ENT-01).
      - Organization.Read.All is required by Teams app-only auth and by the
        BadTenant365 lab-tenant safety gate.

  Office 365 Exchange Online (Application):
    Exchange.ManageAsApp   (covers BOTH Connect-ExchangeOnline and Connect-IPPSSession)

  SharePoint / Office 365 SharePoint Online (Application):
    Sites.FullControl.All  (used by PnP.PowerShell app-only on Linux/macOS)

  Note: stub scenarios will need more Graph permissions as they are implemented
  (e.g. cross-tenant access, access reviews, PIM policies, device registration).

  Entra directory roles to assign to the app's service principal:
    Global Administrator (simplest for a disposable lab tenant), OR least-privilege:
    Exchange Administrator, Compliance Administrator, Teams Administrator,
    SharePoint Administrator, Authentication Policy Administrator.
"@

    if ($CreateAppRegistration) {
        try {
            if (-not (Test-Path -LiteralPath $cerPath)) { throw "Certificate file not found: $cerPath" }
            Import-Module Microsoft.Graph.Applications -ErrorAction Stop
            Write-BtLog "Registering app '$AppName' and uploading certificate..." 'STEP'
            $cerBytes = [System.IO.File]::ReadAllBytes($cerPath)
            $keyCred = @{
                type  = 'AsymmetricX509Cert'
                usage = 'Verify'
                key   = $cerBytes
            }
            $app = New-MgApplication -DisplayName $AppName -SignInAudience 'AzureADMyOrg' -KeyCredentials @($keyCred) -ErrorAction Stop
            Write-BtLog "App registered. ClientId (appId): $($app.AppId)" 'OK'
            # The portal creates the enterprise app (service principal) automatically; Graph
            # does not. Roles and admin consent attach to the service principal, so create it.
            $sp = New-MgServicePrincipal -AppId $app.AppId -ErrorAction Stop
            Write-BtLog "Service principal created: $($sp.Id) (assign directory roles to this one)." 'OK'
            Write-BtLog 'Add API permissions + admin consent + role assignment in the portal (checklist above).' 'INFO'
            return [pscustomobject]@{ ClientId = $app.AppId; CertificateThumbprint = $thumb; CerPath = $cerPath }
        }
        catch {
            Write-BtLog "App registration step failed (do it in the portal instead): $_" 'ERROR'
        }
    }

    [pscustomobject]@{ CertificateThumbprint = $thumb; CerPath = $cerPath }
}
