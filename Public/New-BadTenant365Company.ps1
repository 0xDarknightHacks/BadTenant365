function New-BadTenant365Company {
    <#
    .SYNOPSIS
        Generates a randomized fictional company profile and (optionally) provisions it
        into the tenant via Microsoft Graph, replacing the throwaway CDX dummy content
        with realistic users, groups and departments that act as attack surface.

    .DESCRIPTION
        Generation is local and deterministic given -Seed (so a lab can be reproduced).
        Provisioning (-Provision) is additive: every object created is written to the
        run ledger so Remove-BadTenant365Deployment can delete only what was added.
        Initial passwords are random, require change at next sign-in, and are written to
        the run folder (credentials.csv) - never to the console.

        Existing CDX sample users are handled by the explicit -DisableCdxPersonas switch:
        it DISABLES sign-in (never deletes) only for the stock CDX personas listed in
        data/CompanyProfile.json (cdxPersonas, matched by mailNickname on the tenant's own
        domains), ledgering each as Modified so revert re-enables them.

        Re-runs are safe: users whose UPN already exists are skipped (not ledgered, so
        revert never deletes them); a UPN held by a soft-deleted user is reported with
        the fix (Remove-BadTenant365Deployment -PurgeDeleted, or a different -Seed);
        existing groups with the same name are reused rather than duplicated, except
        mail-enabled or dynamic ones (Graph cannot add members to those): they are skipped
        with a warning and a tool-owned group named "BT365 <name>" is used instead.

    .PARAMETER UserCount
        Number of users to generate (default 40).

    .PARAMETER Provision
        Actually create the objects in the tenant (requires Graph connection).

    .PARAMETER Seed
        RNG seed for reproducible company generation.

    .PARAMETER UsageLocation
        Two-letter country code set on every user (required before a licence can be
        assigned). Default: config 'usageLocation', else 'US'.

    .PARAMETER AssignLicense
        Assign a licence to each created user so they get a mailbox / Teams / OneDrive.
        Uses -LicenseSkuPartNumber, else config 'licenseSkuPartNumber', else the first SKU
        from data licenseSkuPreference with free units. Stops assigning (with a warning)
        when no units are left. Licences are released when revert deletes the users.

    .PARAMETER DisableCdxPersonas
        Disable sign-in for the stock CDX sample users (see DESCRIPTION).
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [int]    $UserCount = 40,
        [string] $DataFile,
        [int]    $Seed = (Get-Random),
        [switch] $Provision,
        [Alias('RemoveExistingDummies')]
        [switch] $DisableCdxPersonas,
        [ValidatePattern('^[A-Za-z]{2}$')]
        [string] $UsageLocation,
        [switch] $AssignLicense,
        [string] $LicenseSkuPartNumber
    )

    if (-not $DataFile) {
        $DataFile = Join-Path (Split-Path $PSScriptRoot -Parent) 'data/CompanyProfile.json'
    }
    if (-not (Test-Path $DataFile)) { throw "Company data file not found: $DataFile" }
    $pool = Get-Content -Path $DataFile -Raw | ConvertFrom-Json

    $rng = [System.Random]::new($Seed)
    function Pick($arr) { $arr[$rng.Next(0, $arr.Count)] }

    # ---- Build the company ----
    $companyName = Pick $pool.companies
    $domain      = if ($script:BtConfig -and $script:BtConfig.organization) { $script:BtConfig.organization }
                   else { ('{0}.onmicrosoft.com' -f ($companyName -replace '[^A-Za-z0-9]','').ToLower()) }

    $users = for ($i = 0; $i -lt $UserCount; $i++) {
        $first = Pick $pool.firstNames
        $last  = Pick $pool.lastNames
        $dept  = Pick $pool.departments
        $title = Pick $pool.titles
        $alias = ('{0}.{1}{2}' -f $first.ToLower(), $last.ToLower(), $i)
        [pscustomobject]@{
            DisplayName       = "$first $last"
            UserPrincipalName = "$alias@$domain"
            MailNickname      = $alias
            Department        = $dept
            JobTitle          = $title
            # A few deliberately high-value targets for attack-path practice
            IsCrownJewel      = ($title -match 'Chief|VP|Director|Finance|HR')
        }
    }

    $groups = foreach ($d in ($users.Department | Select-Object -Unique)) {
        [pscustomobject]@{
            DisplayName  = "$d Team"
            MailNickname = ('grp-{0}' -f ($d -replace '[^A-Za-z0-9]','').ToLower())
            Department   = $d
        }
    }

    $profile = [pscustomobject]@{
        companyName = $companyName
        domain      = $domain
        seed        = $Seed
        userCount   = $users.Count
        groupCount  = $groups.Count
        users       = $users
        groups      = $groups
    }

    Write-BtLog "Generated company '$companyName' - $($users.Count) users, $($groups.Count) groups (seed $Seed)." 'OK'

    if (-not $Provision) {
        # Dry: emit the profile so the caller can inspect/persist it.
        return $profile
    }

    if (-not ($script:BtConnections -and $script:BtConnections['Graph'])) {
        throw 'Provisioning requires a Graph connection. Run Connect-BadTenant365 first.'
    }
    $tenantDesc = Assert-BtLabTenant
    Write-BtLog "Provisioning into $tenantDesc." 'STEP'

    if (-not $UsageLocation) { $UsageLocation = if ($script:BtConfig.usageLocation) { $script:BtConfig.usageLocation } else { 'US' } }
    $UsageLocation = $UsageLocation.ToUpper()

    # Always a fresh run of its own, so company objects never land in a deployment's ledger.
    New-BtRunContext -OutputRoot $script:BtConfig.outputRoot -WhatIfRun:([bool]$WhatIfPreference) -Kind 'Company' | Out-Null

    Import-Module Microsoft.Graph.Users  -ErrorAction Stop
    Import-Module Microsoft.Graph.Groups -ErrorAction Stop
    Import-Module Microsoft.Graph.Identity.DirectoryManagement -ErrorAction Stop
    if ($AssignLicense) { Import-Module Microsoft.Graph.Users.Actions -ErrorAction Stop }

    $credPath = Join-Path $script:BtRunContext.RunDir 'credentials.csv'
    if (-not $WhatIfPreference) {
        'UserPrincipalName,InitialPassword' | Set-Content -Path $credPath -Encoding UTF8
        if (-not ($IsWindows -or $null -eq $IsWindows)) { chmod 600 $credPath 2>$null }
    }

    # ---- Licence selection ----
    $sku = $null; $skuFree = 0
    if ($AssignLicense) {
        if (-not $LicenseSkuPartNumber) { $LicenseSkuPartNumber = $script:BtConfig.licenseSkuPartNumber }
        $skus = @(Get-MgSubscribedSku -All -ErrorAction Stop | Where-Object { $_.CapabilityStatus -eq 'Enabled' })
        $free = { param($k) [int]$k.PrepaidUnits.Enabled - [int]$k.ConsumedUnits }
        $sku = if ($LicenseSkuPartNumber) { $skus | Where-Object SkuPartNumber -eq $LicenseSkuPartNumber | Select-Object -First 1 }
               else { foreach ($pn in @($pool.licenseSkuPreference)) { $k = $skus | Where-Object SkuPartNumber -eq $pn | Select-Object -First 1; if ($k -and (& $free $k) -gt 0) { $k; break } } }
        if (-not $sku) {
            Write-BtLog "No usable licence SKU found ($(if ($LicenseSkuPartNumber) { $LicenseSkuPartNumber } else { 'preference list' })). Available: $(($skus | ForEach-Object { "$($_.SkuPartNumber) free=$(& $free $_)" }) -join '; '). Users will be created unlicensed." 'WARN'
        }
        else {
            $skuFree = & $free $sku
            Write-BtLog "Licensing users with $($sku.SkuPartNumber) ($skuFree unit(s) free)." 'INFO'
        }
    }

    # ---- CDX personas: disable, never delete ----
    if ($DisableCdxPersonas) {
        $tenantDomains = @((Get-MgOrganization -ErrorAction Stop | Select-Object -First 1).VerifiedDomains.Name)
        foreach ($nick in @($pool.cdxPersonas)) {
            $hits = @(Get-MgUser -Filter "mailNickname eq '$nick'" -Property Id,UserPrincipalName,AccountEnabled -ErrorAction Stop |
                      Where-Object { ($_.UserPrincipalName -split '@')[-1] -in $tenantDomains })
            foreach ($h in $hits) {
                if (-not $h.AccountEnabled) { continue }
                if ($PSCmdlet.ShouldProcess($h.UserPrincipalName, 'Disable CDX sample user sign-in')) {
                    try {
                        Update-MgUser -UserId $h.Id -AccountEnabled:$false -ErrorAction Stop
                        Add-BtLedgerEntry -ScenarioId 'COMPANY' -Action Modified -ObjectType EntraUser -ObjectId $h.Id `
                            -PriorState @{ accountEnabled = $true } -Detail "disabled CDX persona $($h.UserPrincipalName)" | Out-Null
                        Write-BtLog "Disabled CDX sample user $($h.UserPrincipalName)." 'OK'
                    }
                    catch { Write-BtLog "Could not disable $($h.UserPrincipalName): $_" 'ERROR' }
                }
            }
        }
    }

    # ---- Groups (reuse existing by name, never duplicate) ----
    # Graph cannot add members to a mail-enabled security group, a distribution list or a dynamic group (only to
    # plain security groups and Microsoft 365 groups). If the group with the department's name is one of those,
    # skip it and use a tool-owned group "BT365 <name>" instead (reused if it exists, else created and ledgered).
    $groupIdByDept = @{}; $groupNameByDept = @{}
    foreach ($g in $groups) {
        $gName = $g.DisplayName; $gNick = $g.MailNickname
        $existing = Get-MgGroup -Filter "displayName eq '$($gName -replace "'","''")'" -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($existing -and -not (Test-BtGroupMembersWritable $existing)) {
            $gName = "BT365 $($g.DisplayName)"; $gNick = "bt365-$($g.MailNickname)"
            Write-BtLog "Group '$($g.DisplayName)' already exists but is mail-enabled or dynamic, so Graph cannot add members to it - skipping it and using the tool-owned group '$gName' instead." 'WARN'
            $existing = Get-MgGroup -Filter "displayName eq '$($gName -replace "'","''")'" -ErrorAction SilentlyContinue | Select-Object -First 1
        }
        if ($existing) {
            $groupIdByDept[$g.Department] = $existing.Id; $groupNameByDept[$g.Department] = $gName
            Write-BtLog "Group '$gName' already exists - reusing it (not ledgered, revert leaves it)." 'WARN'
            continue
        }
        if ($PSCmdlet.ShouldProcess($gName, 'Create group')) {
            try {
                $created = New-MgGroup -DisplayName $gName -MailEnabled:$false `
                    -MailNickname $gNick -SecurityEnabled:$true -ErrorAction Stop
                $groupIdByDept[$g.Department] = $created.Id; $groupNameByDept[$g.Department] = $gName
                Add-BtLedgerEntry -ScenarioId 'COMPANY' -Action Created -ObjectType EntraGroup -ObjectId $created.Id -Detail $gName | Out-Null
            }
            catch { Write-BtLog "Group '$gName' failed: $_" 'ERROR' }
        }
    }

    # ---- Users ----
    $memberCount = 0; $licensed = 0; $createdCount = 0; $skipped = 0
    foreach ($u in $users) {
        $upnQ = $u.UserPrincipalName -replace "'","''"
        if (Get-MgUser -Filter "userPrincipalName eq '$upnQ'" -ErrorAction SilentlyContinue) {
            Write-BtLog "User '$($u.UserPrincipalName)' already exists - skipped (not ledgered)." 'WARN'; $skipped++; continue
        }
        $deleted = Get-MgDirectoryDeletedItemAsUser -Filter "userPrincipalName eq '$upnQ'" -ErrorAction SilentlyContinue
        if (-not $deleted) {
            # Soft-deleted users get their UPN prefixed with the object id; match on mailNickname too.
            $deleted = Get-MgDirectoryDeletedItemAsUser -Filter "mailNickname eq '$($u.MailNickname)'" -ErrorAction SilentlyContinue
        }
        if ($deleted) {
            Write-BtLog "User '$($u.UserPrincipalName)' is in the Entra recycle bin, so the name is reserved - skipped. Purge it (Remove-BadTenant365Deployment -PurgeDeleted on that run) or use another -Seed." 'WARN'
            $skipped++; continue
        }

        if ($PSCmdlet.ShouldProcess($u.UserPrincipalName, 'Create user')) {
            try {
                $pwd = New-BtPassword
                $passwordProfile = @{ Password = $pwd; ForceChangePasswordNextSignIn = $true }
                $created = New-MgUser -DisplayName $u.DisplayName -UserPrincipalName $u.UserPrincipalName `
                    -MailNickname $u.MailNickname -AccountEnabled:$true `
                    -Department $u.Department -JobTitle $u.JobTitle -UsageLocation $UsageLocation `
                    -PasswordProfile $passwordProfile -ErrorAction Stop
                Add-BtLedgerEntry -ScenarioId 'COMPANY' -Action Created -ObjectType EntraUser -ObjectId $created.Id -Detail $u.UserPrincipalName | Out-Null
                "$($u.UserPrincipalName),$pwd" | Add-Content -Path $credPath -Encoding UTF8
                $createdCount++

                # Department group membership. Not ledgered separately: memberships vanish
                # when the user/group are deleted on revert.
                $gid = $groupIdByDept[$u.Department]
                if ($gid) {
                    # A just-created group or user may not have replicated yet (Graph answers "does not exist"): retry with backoff.
                    $added = $false
                    for ($gt = 1; $gt -le 5 -and -not $added; $gt++) {
                        try { New-MgGroupMember -GroupId $gid -DirectoryObjectId $created.Id -ErrorAction Stop; $added = $true; $memberCount++ }
                        catch {
                            if ("$_" -match 'does not exist|NotFound|Request_ResourceNotFound' -and $gt -lt 5) {
                                Write-BtLog "Group membership for '$($u.UserPrincipalName)' not ready yet (try $gt), retrying." 'INFO'
                                Start-Sleep -Seconds (3 * $gt)
                            }
                            else { Write-BtLog "Adding '$($u.UserPrincipalName)' to '$($groupNameByDept[$u.Department])' failed: $(("$_" -split "`n")[0])" 'ERROR'; break }
                        }
                    }
                }

                if ($sku) {
                    if ($licensed -ge $skuFree) {
                        if ($licensed -eq $skuFree) { Write-BtLog "No $($sku.SkuPartNumber) units left; remaining users stay unlicensed." 'WARN'; $licensed++ }
                    }
                    else {
                        # A just-created user may not have replicated yet: Graph answers 404
                        # (Request_ResourceNotFound). Retry with backoff before giving up.
                        $done = $false
                        for ($try = 1; $try -le 6 -and -not $done; $try++) {
                            try { Set-MgUserLicense -UserId $created.Id -AddLicenses @(@{ SkuId = $sku.SkuId }) -RemoveLicenses @() -ErrorAction Stop | Out-Null; $done = $true; $licensed++ }
                            catch {
                                if ("$_" -match 'Request_ResourceNotFound|NotFound' -and $try -lt 6) { Start-Sleep -Seconds (3 * $try) }
                                else { Write-BtLog "Licensing '$($u.UserPrincipalName)' failed: $(("$_" -split "`n")[0])" 'ERROR'; break }
                            }
                        }
                    }
                }
            }
            catch { Write-BtLog "User '$($u.UserPrincipalName)' failed: $_" 'ERROR' }
        }
    }

    if ($WhatIfPreference) { Write-BtLog 'WhatIf: nothing was created.' 'INFO'; return $profile }
    $licMsg = if ($sku) { ", $([Math]::Min($licensed,$skuFree)) licensed with $($sku.SkuPartNumber)" } else { '' }
    Write-BtLog "Company provisioned: $createdCount user(s) created, $skipped skipped, $memberCount group membership(s)$licMsg. Credentials: $credPath" 'OK'
    $profile
}

function Test-BtGroupMembersWritable {
    <#
    .SYNOPSIS
        $true when Microsoft Graph can add members to the group: a plain security group or a Microsoft 365 (Unified) group.
        $false for mail-enabled security groups, distribution lists and dynamic-membership groups.
    #>
    param([Parameter(Mandatory)] $Group)
    $types = @($Group.GroupTypes)
    if ($types -contains 'DynamicMembership') { return $false }
    if ($types -contains 'Unified') { return $true }
    -not [bool]$Group.MailEnabled
}

function New-BtPassword {
    <#
    .SYNOPSIS
        16-char initial password from a cryptographic RNG, guaranteed to contain upper,
        lower, digit and symbol (meets Entra complexity).
    #>
    param([int] $Length = 16)
    $sets = @('ABCDEFGHJKLMNPQRSTUVWXYZ', 'abcdefghijkmnopqrstuvwxyz', '23456789', '!#$%*@-_')
    $all  = -join $sets
    $chars = [System.Collections.Generic.List[char]]::new()
    foreach ($set in $sets) { $chars.Add($set[[System.Security.Cryptography.RandomNumberGenerator]::GetInt32($set.Length)]) }
    while ($chars.Count -lt $Length) { $chars.Add($all[[System.Security.Cryptography.RandomNumberGenerator]::GetInt32($all.Length)]) }
    # Fisher-Yates shuffle with the CSPRNG
    for ($i = $chars.Count - 1; $i -gt 0; $i--) {
        $j = [System.Security.Cryptography.RandomNumberGenerator]::GetInt32($i + 1)
        $t = $chars[$i]; $chars[$i] = $chars[$j]; $chars[$j] = $t
    }
    -join $chars
}
