@{
    # Shared per-object-type revert map.
    #
    # The ledger records WHAT was touched (objectType + objectId + priorState).
    # This table says HOW to undo each object type. The engine (Invoke-BtRevertEntry)
    # routes on 'Surface' + 'Action' and uses 'CreatedUndo' / 'ModifiedUndo' as the
    # documented approach. Keep this table and the ledger objectType values in sync.
    #
    # Surfaces: Graph | Exchange | Compliance | Teams | SharePoint
    # Action semantics:
    #   Created  -> object did not exist before; undo = delete it (CreatedUndo).
    #   Modified -> object existed; undo = write priorState back (ModifiedUndo).

    ConditionalAccessPolicy = @{
        Surface     = 'Graph'
        CreatedUndo = 'Remove-MgIdentityConditionalAccessPolicy -ConditionalAccessPolicyId <id>'
        ModifiedUndo= 'Update-MgIdentityConditionalAccessPolicy with priorState'
    }
    GraphResource = @{
        # Generic Graph object/singleton. ObjectId = Graph path (e.g. /v1.0/policies/authorizationPolicy).
        Surface     = 'Graph'
        CreatedUndo = 'DELETE the Graph path stored in ObjectId'
        ModifiedUndo= 'PATCH priorState back to the Graph path stored in ObjectId'
    }
    DeviceRegistrationPolicy = @{
        # Updated with PUT (full body), not PATCH. ObjectId = /v1.0/policies/deviceRegistrationPolicy.
        Surface     = 'Graph'
        CreatedUndo = $null  # singleton
        ModifiedUndo= 'PUT the original updatable body (priorState) to the ObjectId path'
    }
    SecurityDefaultsPolicy = @{
        Surface     = 'Graph'
        CreatedUndo = $null  # singleton
        ModifiedUndo= 'Update-MgPolicyIdentitySecurityDefaultEnforcementPolicy -IsEnabled <priorState.isEnabled> (fails while any CA policy is enabled)'
    }
    AuthorizationPolicy = @{
        Surface     = 'Graph'
        CreatedUndo = $null  # singleton; never created
        ModifiedUndo= 'Update-MgPolicyAuthorizationPolicy with priorState'
    }
    AuthenticationMethodsPolicy = @{
        Surface     = 'Graph'
        CreatedUndo = $null
        ModifiedUndo= 'PATCH /policies/authenticationMethodsPolicy/authenticationMethodConfigurations/<id> with priorState (+ @odata.type); ObjectId = configuration id e.g. Sms'
    }
    ActivityBasedTimeoutPolicy = @{
        Surface     = 'Graph'
        CreatedUndo = 'Remove-MgPolicyActivityBasedTimeoutPolicy -ActivityBasedTimeoutPolicyId <id>'
        ModifiedUndo= 'Update-MgPolicyActivityBasedTimeoutPolicy with priorState'
    }
    EntraUser = @{
        Surface     = 'Graph'
        CreatedUndo = 'Remove-MgUser -UserId <id>'
        ModifiedUndo= 'Update-MgUser with priorState'
    }
    EntraGroup = @{
        Surface     = 'Graph'
        CreatedUndo = 'Remove-MgGroup -GroupId <id>'
        ModifiedUndo= 'Update-MgGroup with priorState'
    }
    AppRegistration = @{
        Surface     = 'Graph'
        CreatedUndo = 'Remove-MgApplication -ApplicationId <id>'
        ModifiedUndo= 'Update-MgApplication with priorState'
    }
    RoleAssignment = @{
        Surface     = 'Graph'
        CreatedUndo = 'Remove-MgRoleManagementDirectoryRoleAssignment -UnifiedRoleAssignmentId <id>'
        ModifiedUndo= $null
    }
    DirectoryObject = @{
        Surface     = 'Graph'
        CreatedUndo = 'Remove-MgDirectoryObject -DirectoryObjectId <id>'
        ModifiedUndo= $null
    }

    HostedOutboundSpamFilterPolicy = @{
        Surface     = 'Exchange'
        CreatedUndo = $null  # default policy; modified not created
        ModifiedUndo= 'Set-HostedOutboundSpamFilterPolicy with priorState'
    }
    RemoteDomain = @{
        Surface     = 'Exchange'
        CreatedUndo = 'Remove-RemoteDomain -Identity <id>'
        ModifiedUndo= 'Set-RemoteDomain with priorState'
    }
    TransportRule = @{
        Surface     = 'Exchange'
        CreatedUndo = 'Remove-TransportRule -Identity <id>'
        ModifiedUndo= 'Set-TransportRule with priorState'
    }
    OrganizationConfig = @{
        Surface     = 'Exchange'
        CreatedUndo = $null
        ModifiedUndo= 'Set-OrganizationConfig with priorState'
    }
    ExternalInOutlook = @{
        Surface     = 'Exchange'
        CreatedUndo = $null  # org singleton
        ModifiedUndo= 'Set-ExternalInOutlook with priorState (Enabled)'
    }
    TransportConfig = @{
        Surface     = 'Exchange'
        CreatedUndo = $null  # org singleton
        ModifiedUndo= 'Set-TransportConfig with priorState'
    }
    SharingPolicy = @{
        Surface     = 'Exchange'
        CreatedUndo = $null  # default policy is modified, not created
        ModifiedUndo= 'Set-SharingPolicy -Identity <id> with priorState (Domains)'
    }
    OwaMailboxPolicy = @{
        Surface     = 'Exchange'
        CreatedUndo = $null  # default policy is modified, not created
        ModifiedUndo= 'Set-OwaMailboxPolicy -Identity <id> with priorState'
    }
    MailboxAuditConfig = @{
        Surface     = 'Exchange'
        CreatedUndo = $null
        ModifiedUndo= 'Set-Mailbox / Set-OrganizationConfig with priorState'
    }
    AntiPhishPolicy = @{
        Surface     = 'Exchange'
        CreatedUndo = 'Remove-AntiPhishPolicy -Identity <id>'
        ModifiedUndo= 'Set-AntiPhishPolicy with priorState'
    }
    MalwareFilterPolicy = @{
        Surface     = 'Exchange'
        CreatedUndo = 'Remove-MalwareFilterPolicy -Identity <id>'
        ModifiedUndo= 'Set-MalwareFilterPolicy with priorState'
    }
    HostedContentFilterPolicy = @{
        Surface     = 'Exchange'
        CreatedUndo = 'Remove-HostedContentFilterPolicy -Identity <id>'
        ModifiedUndo= 'Set-HostedContentFilterPolicy with priorState'
    }
    SafeLinksPolicy = @{
        Surface     = 'Exchange'
        CreatedUndo = 'Remove-SafeLinksPolicy -Identity <id>'
        ModifiedUndo= 'Set-SafeLinksPolicy with priorState'
    }
    SafeAttachmentPolicy = @{
        Surface     = 'Exchange'
        CreatedUndo = 'Remove-SafeAttachmentPolicy -Identity <id>'
        ModifiedUndo= 'Set-SafeAttachmentPolicy with priorState'
    }
    EmailTenantSettings = @{
        Surface     = 'Exchange'
        CreatedUndo = $null
        ModifiedUndo= 'Set-EmailTenantSettings with priorState'
    }
    ReportSubmissionPolicy = @{
        Surface     = 'Exchange'
        CreatedUndo = $null
        ModifiedUndo= 'Set-ReportSubmissionPolicy with priorState'
    }
    AdminAuditLogConfig = @{
        Surface     = 'Exchange'
        CreatedUndo = $null
        ModifiedUndo= 'Set-AdminAuditLogConfig with priorState'
    }

    MailboxPermission = @{
        # ObjectId = '<target mailbox>|<principal>' (EXO-08). Created only; the grant is removed, nothing is restored.
        Surface     = 'Exchange'
        CreatedUndo = 'Remove-MailboxPermission -Identity <target> -User <principal> -AccessRights FullAccess -InheritanceType All'
        ModifiedUndo= $null
    }
    SPOSite = @{
        # ObjectId = site URL (SPO-05). Site created by the tool; undo = delete it (skip the recycle bin).
        Surface     = 'SharePoint'
        CreatedUndo = 'Remove-PnPTenantSite -Url <id> -Force -SkipRecycleBin (SPO flavour: Remove-SPOSite + Remove-SPODeletedSite)'
        ModifiedUndo= $null
    }
    HostedConnectionFilterPolicy = @{
        Surface     = 'Exchange'
        CreatedUndo = $null  # default policy is modified, not created
        ModifiedUndo= 'Set-HostedConnectionFilterPolicy -Identity <id> with priorState (IPAllowList, EnableSafeList)'
    }
    AtpPolicyForO365 = @{
        Surface     = 'Exchange'
        CreatedUndo = $null  # org singleton
        ModifiedUndo= 'Set-AtpPolicyForO365 -Identity <id> with priorState'
    }
    TeamsProtectionPolicy = @{
        Surface     = 'Exchange'
        CreatedUndo = $null
        ModifiedUndo= 'Set-TeamsProtectionPolicy -Identity <id> with priorState'
    }
    CsTeamsMessagingPolicy = @{
        Surface     = 'Teams'
        CreatedUndo = $null
        ModifiedUndo= 'Set-CsTeamsMessagingPolicy -Identity <id> with priorState'
    }
    DkimSigningConfig = @{
        Surface     = 'Exchange'
        CreatedUndo = $null
        ModifiedUndo= 'Set-DkimSigningConfig -Identity <domain> with priorState (Enabled)'
    }
    ProtectionAlert = @{
        Surface     = 'Compliance'
        CreatedUndo = 'Remove-ProtectionAlert -Identity <id>'
        ModifiedUndo= 'Set-ProtectionAlert with priorState'
    }
    DlpCompliancePolicy = @{
        Surface     = 'Compliance'
        CreatedUndo = 'Remove-DlpCompliancePolicy -Identity <id>'
        ModifiedUndo= 'Set-DlpCompliancePolicy with priorState'
    }
    RetentionCompliancePolicy = @{
        Surface     = 'Compliance'
        CreatedUndo = 'Remove-RetentionCompliancePolicy -Identity <id>'
        ModifiedUndo= 'Set-RetentionCompliancePolicy with priorState'
    }
    Label = @{
        Surface     = 'Compliance'
        CreatedUndo = 'Remove-Label -Identity <id>'
        ModifiedUndo= $null
    }
    LabelPolicy = @{
        Surface     = 'Compliance'
        CreatedUndo = 'Remove-LabelPolicy -Identity <id>'
        ModifiedUndo= 'Set-LabelPolicy with priorState'
    }

    SPOTenantSetting = @{
        Surface     = 'SharePoint'
        CreatedUndo = $null
        ModifiedUndo= 'Set-SPOTenant with priorState'
    }

    CsTenantFederationConfiguration = @{
        Surface     = 'Teams'
        CreatedUndo = $null
        ModifiedUndo= 'Restore-BtTeamsFederation -Prior <priorState> (allowed/blocked lists, consumer, trial)'
    }
    CsExternalAccessPolicy = @{
        Surface     = 'Teams'
        CreatedUndo = 'Remove-CsExternalAccessPolicy -Identity <id>'
        ModifiedUndo= 'Set-CsExternalAccessPolicy with priorState'
    }
    CsTeamsMeetingPolicy = @{
        Surface     = 'Teams'
        CreatedUndo = 'Remove-CsTeamsMeetingPolicy -Identity <id>'
        ModifiedUndo= 'Set-CsTeamsMeetingPolicy with priorState'
    }
    CsTeamsClientConfiguration = @{
        Surface     = 'Teams'
        CreatedUndo = $null
        ModifiedUndo= 'Set-CsTeamsClientConfiguration with priorState'
    }
    CsTeamsAppPermissionPolicy = @{
        Surface     = 'Teams'
        CreatedUndo = 'Remove-CsTeamsAppPermissionPolicy -Identity <id>'
        ModifiedUndo= 'Set-CsTeamsAppPermissionPolicy with priorState'
    }
}
