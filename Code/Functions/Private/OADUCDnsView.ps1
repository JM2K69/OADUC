<#
    What the console of the DNS shows, as the DNS Manager of Windows (dnsmgmt.msc): the tree (the
    domain, its forward and reverse lookup zones, the folders of a zone) and the rows of the list
    (the zones of a group, the folders and records of a zone or of a folder). A zone keeps its
    records under nodes whose names have several labels (_ldap._tcp.Default-First-Site-Name._sites):
    the console shows them as folders from the right (_sites, Default-First-Site-Name, _tcp) and the
    record by its first label (_ldap); a node another one is below is a folder, its own records in
    it as (same as parent folder). Kept free of Avalonia types but the rows and nodes, so that it is
    tested without a window.
#>

# Where each record of a zone shows: its folder (a relative name: '' for the zone) and its name in
# the list; the folders, each after its parent.
function Get-OADUCDnsFolderLayout {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([AllowEmptyCollection()] [OADUCDnsRecord[]]$Record = @())

    $names = @($Record | ForEach-Object { if ($_.Name -eq '@') { '' } else { $_.Name } } | Select-Object -Unique)
    $folders = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($name in $names) {
        $labels = @($name -split '\.')
        for ($i = 1; $i -lt $labels.Count; $i++) { $null = $folders.Add(($labels[$i..($labels.Count - 1)] -join '.')) }
    }
    $placed = foreach ($each in $Record) {
        $name = if ($each.Name -eq '@') { '' } else { $each.Name }
        if (-not $name) { @{ Record = $each; Folder = ''; Name = '' } }
        elseif ($folders.Contains($name)) { @{ Record = $each; Folder = $name; Name = '' } }
        else {
            $labels = @($name -split '\.')
            @{ Record = $each; Folder = $(if ($labels.Count -gt 1) { $labels[1..($labels.Count - 1)] -join '.' } else { '' }); Name = $labels[0] }
        }
    }
    # Each folder after its parent: by the labels from the right.
    $sorted = @($folders | Sort-Object @{ Expression = { $labels = @($_ -split '\.'); [array]::Reverse($labels); $labels -join "`u{1}" } })
    @{ Folders = [string[]]$sorted; Placed = @($placed) }
}

# The parent of a folder of a zone: the folder of its labels but the first; '' for the zone.
function Get-OADUCDnsParentFolder {
    [CmdletBinding()]
    [OutputType([string])]
    param([AllowEmptyString()] [string]$Folder)

    $labels = @($Folder -split '\.')
    if ($labels.Count -le 1) { return '' }
    $labels[1..($labels.Count - 1)] -join '.'
}

# How the DNS Manager names a zone by its type and where it is: Active Directory-Integrated Primary.
function Get-OADUCDnsZoneTypeText {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCDnsZone]$Zone)

    Get-OADUCText $(switch ($Zone.ZoneType) {
            'Primary' { 'Active Directory-Integrated Primary' }
            'Stub' { 'Active Directory-Integrated Stub' }
            'Forwarder' { 'Active Directory-Integrated Conditional Forwarder' }
            'Secondary' { 'Secondary' }
            default { 'Cache' }
        })
}

# To which servers a zone is replicated, by its partition.
function Get-OADUCDnsPartitionText {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [string]$Partition)

    Get-OADUCText $(switch ($Partition) {
            'Forest' { 'All DNS servers in this forest' }
            'Legacy' { 'All domain controllers in this domain (for Windows 2000 compatibility)' }
            default { 'All DNS servers in this domain' }
        })
}

# The dynamic updates of a zone, as its properties name them.
function Get-OADUCDnsUpdateText {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [string]$DynamicUpdate)

    Get-OADUCText $(switch ($DynamicUpdate) { 'Secure' { 'Secure only' } 'NonsecureAndSecure' { 'Nonsecure and secure' } default { 'None' } })
}

# A zone in one line: its type, where it is replicated, its dynamic updates, its aging.
function Get-OADUCDnsZoneSummary {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCDnsZone]$Zone)

    @(
        Get-OADUCDnsZoneTypeText -Zone $Zone
        Get-OADUCDnsPartitionText -Partition $Zone.Partition
        Get-OADUCText 'Dynamic updates: {0}' (Get-OADUCDnsUpdateText -DynamicUpdate $Zone.DynamicUpdate)
        $(if ($Zone.AgingEnabled) { Get-OADUCText 'Aging: no-refresh {0} h, refresh {1} h' $Zone.NoRefreshInterval $Zone.RefreshInterval } else { Get-OADUCText 'Aging: off' })
    ) -join ' - '
}

# The tree of the DNS of a domain: the domain, its forward and reverse lookup zones (each node its
# Tag: Kind Root, Group, Zone; Zones; Zone).
function New-OADUCDnsTree {
    [CmdletBinding()]
    [OutputType([AvaloniaTreeNode])]
    param([Parameter(Mandatory)] [string]$DomainName, [AllowEmptyCollection()] [OADUCDnsZone[]]$Zone = @())

    $root = [AvaloniaTreeNode]@{ Header = $DomainName; IsExpanded = $true; Tag = @{ Kind = 'Root'; Zones = @($Zone) } }
    Set-OADUCTreeNodeIcon -Node $root -Name 'server'
    foreach ($group in @(@('Forward', 'Forward Lookup Zones'), @('Reverse', 'Reverse Lookup Zones'))) {
        $zones = @($Zone | Where-Object Kind -EQ $group[0])
        $node = [AvaloniaTreeNode]@{ Header = Get-OADUCText $group[1]; IsExpanded = $true; Parent = $root; Tag = @{ Kind = 'Group'; Group = $group[0]; Zones = $zones } }
        Set-OADUCTreeNodeIcon -Node $node -Name 'folder'
        foreach ($each in $zones) {
            $child = [AvaloniaTreeNode]@{ Header = $each.Name; Parent = $node; ToolTip = Get-OADUCDnsZoneSummary -Zone $each; Tag = @{ Kind = 'Zone'; Zone = $each; Folder = '' } }
            Set-OADUCTreeNodeIcon -Node $child -Name 'globe'
            $node.Children.Add($child)
        }
        $root.Children.Add($node)
    }
    $root
}

# The folders of a zone added below its node, once its records are read: each one its Tag (Kind
# Folder, Zone, Folder: its relative name).
function Add-OADUCDnsFolderNode {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'The nodes of a tree.')]
    param([Parameter(Mandatory)] [AvaloniaTreeNode]$ZoneNode, [Parameter(Mandatory)] [hashtable]$Layout)

    $ZoneNode.Children.Clear()
    $nodes = @{ '' = $ZoneNode }
    foreach ($folder in $Layout.Folders) {
        $parent = $nodes[(Get-OADUCDnsParentFolder -Folder $folder)]
        if (-not $parent) { $parent = $ZoneNode }
        $node = [AvaloniaTreeNode]@{ Header = @($folder -split '\.')[0]; Parent = $parent; ToolTip = "$folder.$($ZoneNode.Tag.Zone.Name)"; Tag = @{ Kind = 'Folder'; Zone = $ZoneNode.Tag.Zone; Folder = $folder } }
        Set-OADUCTreeNodeIcon -Node $node -Name 'folder'
        $parent.Children.Add($node)
        $nodes[$folder] = $node
    }
}

# The rows of the list for a node of the tree: the zones of a group (or of the domain), or the
# folders and records of a zone or of a folder.
function Get-OADUCDnsRow {
    [CmdletBinding()]
    [OutputType([AvaloniaDnsRow])]
    param([Parameter(Mandatory)] [hashtable]$Tag, [hashtable]$Layout)

    $folderData = Get-OADUCIconData -Name 'folder'
    switch ($Tag.Kind) {
        { $_ -in 'Root', 'Group' } {
            foreach ($zone in @($Tag.Zones)) {
                [AvaloniaDnsRow]@{ IconData = Get-OADUCIconData -Name 'globe'; IconBrush = $script:OADUCIconBrush['globe']; Name = $zone.Name; Type = Get-OADUCDnsZoneTypeText -Zone $zone; Data = Get-OADUCDnsPartitionText -Partition $zone.Partition; Kind = 'Zone'; Item = $zone }
            }
        }
        default {
            if (-not $Layout) { return }
            $here = "$($Tag.Folder)"
            foreach ($folder in @($Layout.Folders | Where-Object { (Get-OADUCDnsParentFolder -Folder $_) -eq $here })) {
                [AvaloniaDnsRow]@{ IconData = $folderData; IconBrush = $script:OADUCIconBrush['folder']; Name = @($folder -split '\.')[0]; Kind = 'Folder'; Item = $folder }
            }
            $static = Get-OADUCText 'static'
            foreach ($placed in @($Layout.Placed | Where-Object { $_.Folder -eq $here })) {
                $record = $placed.Record
                [AvaloniaDnsRow]@{
                    IconData = Get-OADUCIconData -Name 'document'; IconBrush = $script:OADUCIconBrush['document']
                    Name = $(if ($placed.Name) { $placed.Name } else { Get-OADUCText '(same as parent folder)' })
                    Type = $(if ($script:OADUCDnsTypeText.ContainsKey($record.Type)) { Get-OADUCText $script:OADUCDnsTypeText[$record.Type] } else { $record.Type })
                    Data = $record.Data
                    TimeStamp = $(if ($record.TimeStamp) { ([datetime]$record.TimeStamp).ToLocalTime().ToString('g') } else { $static })
                    Kind = 'Record'; Item = $record
                }
            }
        }
    }
}
