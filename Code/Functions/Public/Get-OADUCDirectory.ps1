function Get-OADUCDirectory {
    <#
    .SYNOPSIS
        Reads the domain, its organizational units and containers from Active Directory over LDAP.
    .DESCRIPTION
        Reads the domain as Active Directory Users and Computers shows it: the domain, its
        organizational units, its containers (CN=Users, CN=Computers...) and its builtin domain, by
        name below each parent; the containers shown only in the advanced view
        (showInAdvancedViewOnly: CN=System and what is in it) are not read. Works with Windows and
        Samba domain controllers, from Windows and Linux, through
        System.DirectoryServices.Protocols.

        The rights of the account are read with it: the classes of objects it may create in each
        container (allowedChildClassesEffective), and whether it is an administrator of the domain.
        The configuration of OADUC for the domain (Get-OADUCConfiguration: SYSVOL\<domain>\OADUC\
        Configuration.psd1) is read with it, and used from then on.

        The domain is read from its PDC emulator (the fSMORoleOwner of the domain), where the
        configuration of the domain is written, unless -Server gives another domain controller
        (Samba does not replicate SYSVOL).

        Authentication:
        - Windows: the identity of the session (Kerberos), or -Credential.
        - Linux: a Kerberos ticket (kinit user@REALM), which needs the SASL GSSAPI module
          (Debian/Ubuntu: libsasl2-modules-gssapi-mit); or -Credential with -UseSsl.
        A password is never sent over plain LDAP.
    .PARAMETER Server
        Domain controller to read from: its DNS name (Kerberos needs the name, not the IP address).
        By default, the PDC emulator of the domain, found by the computer itself when it is a
        domain controller, else by a domain controller of the domain of the computer (Windows
        locates one); the domain controller found when the PDC emulator cannot be reached.
    .PARAMETER Credential
        Account to read the directory with, instead of the current identity.
    .PARAMETER UseSsl
        LDAPS (port 636). The certificate of the server must be trusted by the system.
    .PARAMETER Port
        LDAP port, when not 389 (636 with -UseSsl).
    .EXAMPLE
        Get-OADUCDirectory
    .EXAMPLE
        # Linux, Samba AD: Kerberos ticket first
        kinit administrator@HARDENBOX.LABO
        Get-OADUCDirectory -Server dc.hardenbox.labo
    .EXAMPLE
        Get-OADUCDirectory -Server dc.contoso.com -Credential (Get-Credential) -UseSsl
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/get-oaducdirectory/
    #>
    [CmdletBinding()]
    [OutputType([OADUCDirectory])]
    Param(
        [string]$Server,

        [pscredential]$Credential,

        [switch]$UseSsl,

        [ValidateRange(1, 65535)]
        [int]$Port
    )

    # Without -Server: the PDC emulator of the domain, once a domain controller says which.
    $chosen = [bool]$Server
    $Server = Resolve-OADUCDomainServer -Server $Server

    $connection = New-OADUCLdapConnection -Server $Server -Credential $Credential -UseSsl:$UseSsl -Port $Port
    $retarget = $null
    try {
        $rootDse = Invoke-OADUCLdapSearch -Connection $connection -SearchBase '' -Scope Base -Attribute 'defaultNamingContext', 'dnsHostName', 'vendorName', 'vendorVersion', 'configurationNamingContext'
        $domainDN = Get-OADUCLdapValue $rootDse 'defaultNamingContext'
        $dnsHostName = Get-OADUCLdapValue $rootDse 'dnsHostName'
        if (-not $domainDN) { throw "$Server did not give its default naming context: is it a domain controller?" }
        $reached = if ($dnsHostName) { $dnsHostName } else { $Server }

        # allowedChildClassesEffective: what the account may create there, for its rights.
        $domain = Invoke-OADUCLdapSearch -Connection $connection -SearchBase $domainDN -Scope Base -Attribute 'description', 'wellKnownObjects', 'allowedChildClassesEffective', 'fSMORoleOwner'
        if (-not $domain) { throw "The domain object $domainDN cannot be read: the account has no access to the directory (anonymous bind?)." }
        $pdc = Get-OADUCPdcEmulator -Connection $connection -DomainEntry $domain
        # Found by another domain controller: read from it (below).
        if (-not $chosen -and $pdc -and -not [string]::Equals($pdc, $reached, [System.StringComparison]::OrdinalIgnoreCase)) { $retarget = $pdc }
        if (-not $retarget) {
            # The containers the view shows: the OUs, the builtin domain, the containers not kept
            # for the advanced view.
            $containers = @(Invoke-OADUCLdapSearch -Connection $connection -SearchBase $domainDN -Scope Subtree `
                    -Filter '(|(objectClass=organizationalUnit)(objectClass=builtinDomain)(&(objectClass=container)(!(showInAdvancedViewOnly=TRUE))))' `
                    -Attribute 'name', 'objectClass', 'description', 'showInAdvancedViewOnly', 'allowedChildClassesEffective')
            $account = Get-OADUCLdapAccount -Connection $connection

            $directory = ConvertTo-OADUCLdapDirectory -Server $reached -VendorName (Get-OADUCLdapValue $rootDse 'vendorName') -DomainEntry $domain `
                -ContainerEntry $containers -EffectiveRights
            $directory.Account = $account
            $directory.ServerVersion = "$(Get-OADUCLdapValue $rootDse 'vendorVersion')"
            # The configuration of OADUC for the domain is changed by its administrators only.
            $directory.IsDomainAdministrator = Test-OADUCDomainAdministrator -Connection $connection -DomainDistinguishedName $domainDN -Account $account
            # What another account manages is read from its SIDs (its own, its groups); an
            # administrator manages everything.
            if (-not $directory.IsDomainAdministrator -and $account -and $account -ne 'Anonymous') {
                try {
                    $sids = @(Get-OADUCAccountGroupSid -Connection $connection -DomainDistinguishedName $domainDN -Account $account)
                    if ($sids.Count) { $directory.AccountSid = $sids[0]; $directory.ManagerSids = [string[]]$sids }
                } catch {
                    Write-Verbose "The groups of $account are not read: $($_.Exception.GetBaseException().Message)"
                }
            }
            # The NetBIOS name of the domain (CORP): not a reason to fail the reading.
            $configuration = Get-OADUCLdapValue $rootDse 'configurationNamingContext'
            if ($configuration) {
                try {
                    $crossRef = @(Invoke-OADUCLdapSearch -Connection $connection -SearchBase "CN=Partitions,$configuration" -Scope OneLevel `
                            -Filter "(&(objectClass=crossRef)(nCName=$(ConvertTo-OADUCLdapFilterValue $domainDN)))" -Attribute 'nETBIOSName') | Select-Object -First 1
                    if ($crossRef) { $directory.NetBiosName = Get-OADUCLdapValue $crossRef 'nETBIOSName' }
                } catch {
                    Write-Verbose "The NetBIOS name of the domain is not read: $($_.Exception.GetBaseException().Message)"
                }
            }
        }
    } catch {
        Write-OADUCLogEntry -Level Error -Source 'LDAP' -Message "The domain cannot be read from ${Server}." -ErrorRecord $_
        throw
    } finally {
        $connection.Dispose()
    }
    if ($retarget) {
        $again = @{}
        foreach ($name in 'Credential', 'UseSsl', 'Port') { if ($PSBoundParameters.ContainsKey($name)) { $again[$name] = $PSBoundParameters[$name] } }
        try {
            return Get-OADUCDirectory -Server $retarget @again
        } catch {
            Write-Warning "The PDC emulator of the domain, $retarget, cannot be read ($($_.Exception.GetBaseException().Message)): the domain is read from $reached."
            return Get-OADUCDirectory -Server $reached @again
        }
    }
    $directory.PdcEmulator = $pdc
    # The changes connect again as the directory was read.
    $directory.Credential = $Credential
    $directory.UseSsl = [bool]$UseSsl
    $directory.Port = $Port
    # The configuration of OADUC for this domain, from its SYSVOL.
    Use-OADUCDomainConfiguration -Directory $directory
    # And the tier of the account in the central audit log.
    if ("$((Get-OADUCConfigurationData).Audit.Path)".Trim()) {
        $connection = New-OADUCDirectoryConnection -Directory $directory
        try { Update-OADUCAuditTier -Connection $connection -Directory $directory } finally { $connection.Dispose() }
    }
    $directory
}
