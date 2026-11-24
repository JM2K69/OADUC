<#
    The directory of a domain as the consoles of OADUC show it: the domain and its containers (the
    organizational units, the containers such as CN=Users, the builtin domain), as Active Directory
    Users and Computers shows them. OADUCDirectory holds it in memory (a sample, the tests);
    OADUCLdapDirectory reads it over LDAP from a domain controller and writes its changes there.

    A change goes through AssertWritable: refused for a directory read only, and asked first to the
    add-ons (BeforeChange, for a domain only) before anything is written.
#>

enum OADUCContainerKind {
    Domain
    OrganizationalUnit
    Container
    Builtin
}

class OADUCContainer {
    [string]$Name
    [string]$DistinguishedName
    [OADUCContainerKind]$Kind
    [string]$Description
    # Shown only in the advanced view, as Active Directory Users and Computers does
    # (showInAdvancedViewOnly): CN=System, CN=Program Data...
    [bool]$IsAdvanced
    # The classes of objects the account may create in it (allowedChildClassesEffective); in
    # memory, every class.
    [string[]]$CreatableClasses = @('*')
    [System.Collections.Generic.List[OADUCContainer]]$Children
    [OADUCContainer]$Parent

    OADUCContainer() {
        $this.Children = [System.Collections.Generic.List[OADUCContainer]]::new()
    }

    # The account may create objects of a class in it (user, group, computer, organizationalUnit).
    [bool] CanCreate([string]$Class) {
        return $this.CreatableClasses -contains '*' -or $this.CreatableClasses -contains $Class
    }

    [string] ToString() { return $this.Name }
}

class OADUCDirectory {
    [string]$DomainName
    # NetBIOS name of the domain (CORP): the account is DOMAIN\user; empty when not read
    [string]$NetBiosName
    [OADUCContainer]$Domain
    # Where the directory comes from, shown by the consoles
    [string]$Source = 'in memory'
    # The changes are refused
    [bool]$IsReadOnly
    # Sample data shown because no domain was discovered
    [bool]$IsDemonstration
    # Account the directory was read with (NetBIOS domain and user name); $null in memory
    [string]$Account
    # The SID of the account, read with its tier: written in its entries of the audit log
    [string]$AccountSid = ''
    # The account is an administrator of the domain (Domain Admins, Enterprise Admins,
    # Administrators): it changes the configuration of OADUC for the domain. In memory, the
    # directory is the one of its user.
    [bool]$IsDomainAdministrator = $true
    # The tier of the account in the central audit log (Audit.Path, Audit.Tiers): Tier0, Tier1,
    # Tier2 or Unassigned; empty without it
    [string]$AuditTier = ''

    OADUCDirectory([string]$DomainName) {
        if ([string]::IsNullOrWhiteSpace($DomainName)) { throw 'The domain name is required.' }
        $this.DomainName = $DomainName
        $this.Domain = [OADUCContainer]::new()
        $this.Domain.Name = $DomainName
        $this.Domain.DistinguishedName = (($DomainName.Split('.') | ForEach-Object { "DC=$_" }) -join ',')
        $this.Domain.Kind = [OADUCContainerKind]::Domain
    }

    # A container of the domain by its distinguished name (case-insensitive); $null when not there.
    [OADUCContainer] FindContainer([string]$DistinguishedName) {
        $Stack = [System.Collections.Generic.Stack[OADUCContainer]]::new()
        $Stack.Push($this.Domain)
        while ($Stack.Count) {
            $Container = $Stack.Pop()
            if ([string]::Equals($Container.DistinguishedName, $DistinguishedName, [System.StringComparison]::OrdinalIgnoreCase)) { return $Container }
            foreach ($Child in $Container.Children) { $Stack.Push($Child) }
        }
        return $null
    }

    # Every container of the domain, the domain first, each parent before its children.
    [OADUCContainer[]] GetContainers() {
        $List = [System.Collections.Generic.List[OADUCContainer]]::new()
        $Stack = [System.Collections.Generic.Stack[OADUCContainer]]::new()
        $Stack.Push($this.Domain)
        while ($Stack.Count) {
            $Container = $Stack.Pop()
            $List.Add($Container)
            for ($i = $Container.Children.Count - 1; $i -ge 0; $i--) { $Stack.Push($Container.Children[$i]) }
        }
        return $List.ToArray()
    }

    # Parent DN: what follows the first comma that is not escaped.
    static [string] GetParentDistinguishedName([string]$DistinguishedName) {
        $Match = [regex]::Match($DistinguishedName, '(?<!\\),')
        if ($Match.Success) { return $DistinguishedName.Substring($Match.Index + 1) }
        return $null
    }

    # A value of a relative distinguished name, escaped as RFC 4514 says: , + " \ < > ; = and a
    # # or a space first, a space last.
    static [string] EscapeRdnValue([string]$Value) {
        $Text = $Value -replace '([,\\+"<>;=])', '\$1'
        if ($Text.StartsWith('#') -or $Text.StartsWith(' ')) { $Text = '\' + $Text }
        if ($Text.EndsWith(' ') -and -not $Text.EndsWith('\ ')) { $Text = $Text.Substring(0, $Text.Length - 1) + '\ ' }
        return $Text
    }

    # The value of the first relative distinguished name of a DN, unescaped: Paris for
    # OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com.
    static [string] GetRdnValue([string]$DistinguishedName) {
        $Match = [regex]::Match($DistinguishedName, '^[^=]+=((?:\\.|[^,\\])*)')
        if (-not $Match.Success) { return $DistinguishedName }
        return [regex]::Replace($Match.Groups[1].Value, '\\(.)', '$1')
    }

    # Adds a container read, below its parent.
    [OADUCContainer] AddContainer([OADUCContainer]$Parent, [string]$Name, [string]$DistinguishedName, [OADUCContainerKind]$Kind) {
        if ($null -eq $Parent) { throw "The parent of $DistinguishedName is not in the directory." }
        $Container = [OADUCContainer]::new()
        $Container.Name = $Name
        $Container.DistinguishedName = $DistinguishedName
        $Container.Kind = $Kind
        $Container.Parent = $Parent
        $Parent.Children.Add($Container)
        return $Container
    }

    # Adds an organizational unit named $Name below $Parent, its DN made from its name.
    [OADUCContainer] AddOrganizationalUnit([OADUCContainer]$Parent, [string]$Name) {
        $DistinguishedName = 'OU={0},{1}' -f [OADUCDirectory]::EscapeRdnValue($Name), $Parent.DistinguishedName
        return $this.AddContainer($Parent, $Name, $DistinguishedName, [OADUCContainerKind]::OrganizationalUnit)
    }

    # The containers by name below each parent, as Active Directory Users and Computers shows them.
    [void] SortContainers() {
        foreach ($Container in $this.GetContainers()) {
            $Container.Children.Sort([System.Comparison[OADUCContainer]] { param($a, $b) [string]::Compare($a.Name, $b.Name, $true) })
        }
    }

    # The configuration of OADUC for the domain: where it is, and its bytes ($null: none).
    [string] GetConfigurationPath() {
        return "SYSVOL\$($this.DomainName)\OADUC\Configuration.psd1 ($($this.Source))"
    }

    [byte[]] ReadConfigurationFile() {
        return $this.LoadConfigurationFile()
    }

    # Writes the configuration of the domain; empty bytes remove it.
    [void] WriteConfigurationFile([byte[]]$Bytes) {
        $this.AssertWritable()
        $this.SaveConfigurationFile($Bytes)
    }

    # A change of the directory: refused when it is read only, then asked to the add-ons.
    hidden [void] AssertWritable() {
        if ($this.IsReadOnly) { throw "The directory of $($this.DomainName) is read only ($($this.Source)): nothing is changed." }
        $this.BeforeChange()
    }

    # In memory, no add-on is asked: the directory is not the domain.
    hidden [void] BeforeChange() {}

    hidden [byte[]]$ConfigurationBytes
    hidden [byte[]] LoadConfigurationFile() { return $this.ConfigurationBytes }
    hidden [void] SaveConfigurationFile([byte[]]$Bytes) { $this.ConfigurationBytes = if ($Bytes -and $Bytes.Length) { $Bytes } else { $null } }
}

# Directory read from a domain over LDAP (Get-OADUCDirectory); its changes are written to the
# domain controller it was read from.
class OADUCLdapDirectory : OADUCDirectory {
    # Domain controller the directory was read from, and that the changes go to
    [string]$Server
    # Directory service of the domain controller: 'Samba AD' or 'Active Directory' (Windows)
    [string]$ServerType
    # Version of Samba on the domain controller (vendorVersion of its rootDSE); empty for Windows
    [string]$ServerVersion
    # The PDC emulator of the domain (DNS name); empty when unknown
    [string]$PdcEmulator
    # How the directory was read, to connect again for the changes
    hidden [pscredential]$Credential
    hidden [bool]$UseSsl
    hidden [int]$Port

    OADUCLdapDirectory([string]$DomainName, [string]$DomainDistinguishedName, [string]$Server, [string]$ServerType) : base($DomainName) {
        $this.Domain.DistinguishedName = $DomainDistinguishedName
        $this.Server = $Server
        $this.ServerType = $ServerType
        $this.Source = "read over LDAP from $Server ($ServerType)"
    }

    # The directory is read from the PDC emulator, or from a domain controller of a domain whose
    # PDC emulator is not known.
    [bool] IsPdcEmulator() {
        return -not $this.PdcEmulator -or [string]::Equals($this.Server, $this.PdcEmulator, [System.StringComparison]::OrdinalIgnoreCase)
    }

    static [string] GetServerType([string]$VendorName) {
        if ($VendorName -match 'Samba') { return 'Samba AD' }
        return 'Active Directory'
    }

    # A change of the domain: an add-on may refuse it (its hook BeforeChange), before anything is
    # written.
    hidden [void] BeforeChange() {
        Invoke-OADUCAddOnBeforeChange -Directory $this
    }

    # The configuration of the domain in the SYSVOL share of the domain controller.
    [string] GetConfigurationPath() {
        return "\\$($this.Server)\SYSVOL\$($this.DomainName)\OADUC\Configuration.psd1"
    }

    hidden [byte[]] LoadConfigurationFile() {
        return Read-OADUCSysvolItem -Directory $this -Share 'SYSVOL' -Path "$($this.DomainName)\OADUC\Configuration.psd1"
    }

    hidden [void] SaveConfigurationFile([byte[]]$Bytes) {
        if ($Bytes -and $Bytes.Length) {
            Write-OADUCSysvolItem -Directory $this -Share 'SYSVOL' -Base $this.DomainName -Path 'OADUC\Configuration.psd1' -Bytes $Bytes
        } else {
            Remove-OADUCSysvolItem -Directory $this -Share 'SYSVOL' -Path "$($this.DomainName)\OADUC\Configuration.psd1"
        }
        Write-OADUCAuditEntry -Directory $this -Action 'SaveConfiguration' -Target $this.GetConfigurationPath() -Details @{ Removed = -not ($Bytes -and $Bytes.Length) }
    }
}
