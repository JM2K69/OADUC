<#
    The permissions of the DNS: a zone and the node of its records are objects of the directory,
    whose permissions the Security page of the properties (OADUCPropertiesSecurity.ps1) reads and
    changes as those of any object; over LDAP, nothing more is needed. In memory, they are made here
    once by DN: the partitions of the DNS (DomainDnsZones, ForestDnsZones), heads of their own that
    inherit nothing from the domain, with the permissions of dns of the description; CN=MicrosoftDNS;
    the zones, with those of their description; the nodes of their records.
#>

# The Security page of the window of a zone or of a record: the panel of the properties of an
# object on $Panel, for the object $DistinguishedName, read when its tab $Tab is first shown; why
# not in $ErrorText. Changed through the directory (the add-ons, the audit log) unless read only.
function Add-OADUCDnsSecurityPage {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [hashtable]$State,
        [Parameter(Mandatory)] [string]$Name,
        [Parameter(Mandatory)] [string]$DistinguishedName,
        [Parameter(Mandatory)] $Tabs,
        [Parameter(Mandatory)] $Tab,
        [Parameter(Mandatory)] $Panel,
        [Parameter(Mandatory)] $ErrorText
    )

    # The names the panel of the properties of an object uses.
    $State.Name = $Name
    $State.DistinguishedName = $DistinguishedName
    $State.Ui.propertiesErrorTextBlock = $ErrorText
    $State.SecurityTab = $Tab
    Add-OADUCPropertiesSecurityPanel -State $State -Panel $Panel -Editable (-not $State.Directory.IsReadOnly)
    $Tabs.add_SelectionChanged({
            param($control)
            $window = [Avalonia.Controls.TopLevel]::GetTopLevel($control)
            $current = $window.Tag
            if (-not $current -or -not [object]::ReferenceEquals($control.SelectedItem, $current.SecurityTab)) { return }
            # The entries in words need the width of the Security page of the properties of an object.
            if ($window.Width -lt 980) { $window.Width = 980 }
            if (-not $current.Security.Loaded) { Update-OADUCPropertiesSecurity -State $current }
        })
}

# An object of the DNS of a directory in memory by its DN, made once; $null when the DNS has none.
function Get-OADUCMemoryDnsItem {
    [CmdletBinding()]
    [OutputType([OADUCObject])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [string]$DistinguishedName)

    if ($null -eq $Directory.DnsSecurityItems) { $Directory.DnsSecurityItems = @{} }
    $key = $DistinguishedName.ToLowerInvariant()
    if ($Directory.DnsSecurityItems.ContainsKey($key)) { return $Directory.DnsSecurityItems[$key] }
    $domain = [regex]::Escape($Directory.Domain.DistinguishedName)
    $item = $null
    if ($DistinguishedName -match "^DC=(DomainDnsZones|ForestDnsZones),$domain$") {
        # The head of a partition: its permissions are its own.
        $security = if ($Directory.DnsMemorySecurity) { $Directory.DnsMemorySecurity.Clone() } else { @{ Owner = ''; Permissions = @(); Aces = $null } }
        $security.InheritanceDisabled = $true
        $item = [OADUCObject]@{ Name = $Matches[1]; DistinguishedName = $DistinguishedName; ObjectClass = 'domainDNS'; MemorySecurity = $security }
    } elseif ($DistinguishedName -match "^CN=MicrosoftDNS,(DC=(DomainDnsZones|ForestDnsZones)|CN=System),$domain$") {
        $item = [OADUCObject]@{ Name = 'MicrosoftDNS'; DistinguishedName = $DistinguishedName; ObjectClass = 'container' }
    } else {
        $zones = @($Directory.GetDnsZones())
        $zone = @($zones | Where-Object { [string]::Equals($_.DistinguishedName, $DistinguishedName, [System.StringComparison]::OrdinalIgnoreCase) })[0]
        if ($zone) {
            $item = [OADUCObject]@{ Name = $zone.Name; DistinguishedName = $zone.DistinguishedName; ObjectClass = 'dnsZone'; MemorySecurity = $zone.MemorySecurity }
        } else {
            $parent = [OADUCDirectory]::GetParentDistinguishedName($DistinguishedName)
            $zone = @($zones | Where-Object { [string]::Equals($_.DistinguishedName, $parent, [System.StringComparison]::OrdinalIgnoreCase) })[0]
            $name = [OADUCDirectory]::GetRdnValue($DistinguishedName)
            if ($zone -and @($Directory.ReadDnsRecords($zone) | Where-Object { [string]::Equals($_.Name, $name, [System.StringComparison]::OrdinalIgnoreCase) }).Count) {
                $item = [OADUCObject]@{ Name = $name; DistinguishedName = $DistinguishedName; ObjectClass = 'dnsNode' }
            }
        }
    }
    if ($item) { $Directory.DnsSecurityItems[$key] = $item }
    $item
}
