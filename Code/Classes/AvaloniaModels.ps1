<#
    Rows and nodes the windows of OADUC bind to.

    These are defined as real PowerShell classes (not PSCustomObject) so that Avalonia's
    reflection-based data binding (TreeDataTemplate / DataGrid columns) can see genuine
    CLR properties on them. Each console adds the ones it needs.
#>

class AvaloniaTreeNode {
    [string]$Header
    # Icon of Resources/Icons (Set-OADUCTreeNodeIcon): its name, path data and colour
    [string]$Icon
    [string]$IconData
    [string]$IconBrush
    [System.Collections.ObjectModel.ObservableCollection[object]]$Children
    [AvaloniaTreeNode]$Parent
    [object]$Tag
    # Bound two-way to TreeViewItem.IsExpanded
    [bool]$IsExpanded
    # What the tooltip of the node says instead of its header
    [string]$ToolTip
    # Greyed when the account does not manage it
    [double]$Opacity = 1.0
    # A shield on the icon of a container that delegates (Get-OADUCDelegationMarker): green when
    # granted, orange when partial
    [bool]$HasDelegation
    [string]$DelegationBrush

    AvaloniaTreeNode() {
        $this.Children = [System.Collections.ObjectModel.ObservableCollection[object]]::new()
    }

    # The tooltip of a tree shows the node ({Binding}): its text.
    [string] ToString() {
        if ($this.ToolTip) { return $this.ToolTip }
        return $this.Header
    }
}

# One item of the status bar of a window: an icon (path data), a text and its tooltip
class AvaloniaStatusItem {
    [string]$IconData
    [string]$Text
    [string]$ToolTip
    # A coloured dot after the text (the version of OADUC: up to date, update available, not checked)
    [bool]$HasBadge
    [string]$BadgeBrush = '#8A8886'
}

# One change of the audit log window, its texts in the language of the interface
class AvaloniaAuditRow {
    # Local time, yyyy-MM-dd HH:mm:ss: sorted as text
    [string]$Time
    [string]$Account
    [string]$Action
    # The object changed (its name) when there is one, else the target (a container, the
    # configuration...)
    [string]$Object
    # The class of the object (User, Group, Computer...), in the language of the interface
    [string]$ObjectClass
    [string]$Computer
    [string]$Domain
    # Tier0, Tier1, Tier2, Unassigned in the central log; empty in the folder of an account
    [string]$Tier
    # What the check of the entry found (Verified, Altered...), as the window shows it
    [string]$Check
    # The entry of Get-OADUCAuditLog (OADUC.AuditEntry)
    [object]$Entry
    # What the search reads, in lower case
    [string]$SearchText
}

# One row of the list of the console of the users and computers: a container of the container, or
# one of its objects, its texts in the language of the interface
class AvaloniaObjectRow {
    [string]$IconData
    [string]$IconBrush
    [string]$Name
    # User, Security Group - Global, Computer, Organizational unit... as Active Directory Users and
    # Computers names them
    [string]$Type
    [string]$Description
    # Where an object found is: its domain and containers (corp.contoso.com/Sites/Paris/Users)
    [string]$Folder
    # An organizational unit, a container: a double-click opens it
    [bool]$IsContainer
    # The OADUCContainer, or the OADUCObject
    [object]$Item
    # Greyed when the account does not manage it
    [double]$Opacity = 1.0
    # A shield on the icon of a container that delegates, and to whom in its tooltip
    [bool]$HasDelegation
    [string]$DelegationBrush
    [string]$ToolTip
}

# One entry of the permissions of an object on its Security page (the properties, in the advanced
# view), its texts in the language of the interface
class AvaloniaSecurityRow {
    # Allow, Deny
    [string]$Type
    [string]$Principal
    [string]$Access
    # The container it is inherited from; None for an entry set on the object
    [string]$InheritedFrom
    [string]$AppliesTo
    # The OADUCPermission
    [object]$Permission
}

# A row of the list of the console of the DNS (Show-OADUCDnsManager): a zone, a folder of a zone,
# or a record
class AvaloniaDnsRow {
    [string]$IconData
    [string]$IconBrush
    [string]$Name
    [string]$Type
    [string]$Data
    # When the record was refreshed, or static
    [string]$TimeStamp
    # Zone, Folder, Record
    [string]$Kind
    # The OADUCDnsZone, the relative name of the folder, or the OADUCDnsRecord
    [object]$Item
}

# A row of the list of the console of the DHCP (Show-OADUCDhcpManager): a server, a scope, a folder
# of a scope, its range and exclusions, a lease, a reservation, an option; its three columns after
# the name those of the node listed (Get-OADUCDhcpColumn)
class AvaloniaDhcpRow {
    [string]$IconData
    [string]$IconBrush
    [string]$Name
    [string]$Column1
    [string]$Column2
    [string]$Column3
    [string]$Column4
    # Server, Scope, Folder, Range, Exclusion, Lease, Reservation, Option, Policy, Definition, Class
    [string]$Kind
    # The OADUCDhcpServer, OADUCDhcpScope, the kind of the folder, the OADUCDhcpRange, the
    # OADUCDhcpLease, OADUCDhcpReservation, OADUCDhcpOption, OADUCDhcpPolicy,
    # OADUCDhcpOptionDefinition or OADUCDhcpClass
    [object]$Item
    # Greyed: an inactive scope, an expired lease, a policy disabled
    [double]$Opacity = 1.0
}

# A role of the domain in the console of the delegation (Start-OADUCDelegationConsole): its name,
# what it gives, its description
class AvaloniaRoleRow {
    [string]$Name
    [string]$Summary
    [string]$Description
    # The OADUCDelegationRole
    [object]$Role
}

# A role or a task a container gives to an account, in the console of the delegation: where, to
# whom, what, whether all its entries are there
class AvaloniaAccessRow {
    [string]$Container
    [string]$Account
    [string]$Granted
    [string]$Kind
    [string]$State
    # 0.45 when the account does not manage the container
    [double]$Opacity = 1
    # The entry of the report (Read-OADUCDelegationReport)
    [object]$Entry
}

# One setting of a password policy, in the language of the interface (Show-OADUCPasswordSettings):
# what, and its value
class AvaloniaSettingRow {
    [string]$Key
    [string]$Value
}

# One setting of the configuration of the domain (Show-OADUCConfiguration): its key, its value and
# its default in words, where its value comes from (the domain, or the default) and its colour
class AvaloniaConfigurationRow {
    [string]$Key
    [string]$Value
    [string]$Default
    [string]$Source
    [string]$SourceBrush
    # The setting (Get-OADUCConfigurationSetting)
    [object]$Setting
}

# One attribute of the page Attributes of the properties of an object, as the Attribute Editor of
# dsa.msc shows it: its name as the schema writes it, its values in words, <not set> without one
class AvaloniaAttributeRow {
    [string]$Name
    [string]$Value
    [bool]$IsSet
}

# One PSO of the Password Settings view (Show-OADUCPasswordSettings)
class AvaloniaPasswordPolicyRow {
    [string]$Precedence
    [string]$Name
    [string]$Description
    # Settings in short: length, history, maximum age, lockout
    [string]$Summary
    # Number of users and groups it directly applies to
    [string]$AppliesTo
    [bool]$IsProtected
    # The PSO (OADUCPasswordPolicy)
    [object]$Policy
}

# One user or group: a subject of a PSO, a result of a search (Show-OADUCPasswordSettings)
class AvaloniaPasswordAccountRow {
    [string]$Name
    # User, or the scope and kind of a group, in the language of the interface
    [string]$Kind
    [string]$IconData
    [string]$DistinguishedName
    # The account (OADUCPasswordAccount); $null for a subject the domain does not have anymore
    [object]$Account
}

# One PSO that concerns an account, in the order of priority (Resultant Password Settings view)
class AvaloniaPasswordCandidateRow {
    [string]$Order
    [string]$Name
    [string]$Precedence
    # Directly, through which groups
    [string]$Through
    [string]$Status
    [string]$StatusBrush
    [string]$Reason
    [bool]$IsApplied
}
