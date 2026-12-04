<#
    What the console of the DHCP shows, as the DHCP console of Windows (dhcpmgmt.msc): the tree (the
    DHCP servers, their scopes and server options; a scope its address pool, address leases,
    reservations and scope options; a reservation its options) and the rows of the list of each
    node, its columns those of its kind. Kept free of Avalonia types but the rows and nodes, so
    that it is tested without a window.
#>

# The kind of a DHCP server, in words.
function Get-OADUCDhcpServerKindText {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer)

    Get-OADUCText $(switch ($DhcpServer.Kind) { 'Windows' { 'DHCP server of Windows' } 'Kea' { 'Kea' } 'Isc' { 'ISC dhcpd' } default { 'In memory' } })
}

# The kind of server a DHCP server behaves as: in memory, the kind it stands for (its description:
# kind), Windows when none is given.
function Get-OADUCDhcpServerBehavior {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer)

    if ($DhcpServer.Kind -ne 'Memory') { return $DhcpServer.Kind }
    if ($DhcpServer.MemoryKind) { $DhcpServer.MemoryKind } else { 'Windows' }
}

# A scope as the tree names it: Scope [10.0.1.0] Paris - Workstations.
function Get-OADUCDhcpScopeHeader {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCDhcpScope]$Scope)

    (Get-OADUCText 'Scope [{0}] {1}' $Scope.ScopeId $Scope.Name).TrimEnd()
}

# The tree of the DHCP: its servers, below a root (Tag: Kind Root, Servers; a server Kind Server,
# Server). Their scopes are added once read (Add-OADUCDhcpScopeNode).
function New-OADUCDhcpTree {
    [CmdletBinding()]
    [OutputType([AvaloniaTreeNode])]
    param([Parameter(Mandatory)] [string]$Title, [AllowEmptyCollection()] [OADUCDhcpServer[]]$DhcpServer = @())

    $root = [AvaloniaTreeNode]@{ Header = $Title; IsExpanded = $true; Tag = @{ Kind = 'Root'; Servers = @($DhcpServer) } }
    Set-OADUCTreeNodeIcon -Node $root -Name 'globe'
    foreach ($each in $DhcpServer) {
        $node = [AvaloniaTreeNode]@{ Header = $each.Name; Parent = $root; ToolTip = "$(Get-OADUCDhcpServerKindText -DhcpServer $each) - $($each.Source)"; Tag = @{ Kind = 'Server'; Server = $each } }
        Set-OADUCTreeNodeIcon -Node $node -Name 'server'
        $root.Children.Add($node)
    }
    $root
}

# A node below a node of the tree, of a kind of the DHCP, its tag with the server and the scope of
# its parent.
function New-OADUCDhcpNode {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'A node of a tree.')]
    [OutputType([AvaloniaTreeNode])]
    param([Parameter(Mandatory)] [AvaloniaTreeNode]$Parent, [Parameter(Mandatory)] [string]$Kind, [Parameter(Mandatory)] [string]$Header, [string]$Icon = 'folder', [hashtable]$Tag = @{})

    $all = @{ Kind = $Kind; Server = $Parent.Tag.Server; Scope = $Parent.Tag.Scope }
    foreach ($key in $Tag.Keys) { $all[$key] = $Tag[$key] }
    $node = [AvaloniaTreeNode]@{ Header = $Header; Parent = $Parent; Tag = $all }
    Set-OADUCTreeNodeIcon -Node $node -Name $Icon
    $Parent.Children.Add($node)
    $node
}

# The scopes of a server added below its node, each with its folders (Address Pool, Address
# Leases, Reservations, Scope Options), then its Server Options.
function Add-OADUCDhcpScopeNode {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'The nodes of a tree.')]
    param([Parameter(Mandatory)] [AvaloniaTreeNode]$ServerNode, [AllowEmptyCollection()] [OADUCDhcpScope[]]$Scope = @())

    $ServerNode.Children.Clear()
    foreach ($each in $Scope) {
        $node = New-OADUCDhcpNode -Parent $ServerNode -Kind 'Scope' -Header (Get-OADUCDhcpScopeHeader -Scope $each) -Tag @{ Scope = $each }
        $node.ToolTip = "$($each.ScopeId)/$($each.PrefixLength) - $($each.StartRange) - $($each.EndRange)"
        if ($each.State -eq 'Inactive') { $node.Opacity = 0.55; $node.ToolTip = "$($node.ToolTip) - $(Get-OADUCText 'Inactive')" }
        $null = New-OADUCDhcpNode -Parent $node -Kind 'Pool' -Header (Get-OADUCText 'Address Pool') -Icon 'library'
        $null = New-OADUCDhcpNode -Parent $node -Kind 'Leases' -Header (Get-OADUCText 'Address Leases') -Icon 'desktop'
        $null = New-OADUCDhcpNode -Parent $node -Kind 'Reservations' -Header (Get-OADUCText 'Reservations') -Icon 'lock-closed'
        $null = New-OADUCDhcpNode -Parent $node -Kind 'ScopeOptions' -Header (Get-OADUCText 'Scope Options') -Icon 'settings'
    }
    $null = New-OADUCDhcpNode -Parent $ServerNode -Kind 'ServerOptions' -Header (Get-OADUCText 'Server Options') -Icon 'settings'
}

# The reservations of a scope added below its node Reservations: each one lists its options.
function Add-OADUCDhcpReservationNode {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'The nodes of a tree.')]
    param([Parameter(Mandatory)] [AvaloniaTreeNode]$ReservationsNode, [AllowEmptyCollection()] [OADUCDhcpReservation[]]$Reservation = @())

    $ReservationsNode.Children.Clear()
    foreach ($each in $Reservation) {
        $node = New-OADUCDhcpNode -Parent $ReservationsNode -Kind 'Reservation' -Header "[$($each.IPAddress)] $($each.Name)".TrimEnd() -Icon 'desktop' -Tag @{ Reservation = $each }
        $node.ToolTip = "$($each.IPAddress) $($each.ClientId) $($each.Description)".TrimEnd()
    }
}

# The headers of the columns of the list for a kind of node: the name, then three (empty: hidden).
function Get-OADUCDhcpColumn {
    [CmdletBinding()]
    [OutputType([string[]])]
    param([Parameter(Mandatory)] [string]$Kind)

    $names = switch ($Kind) {
        'Root' { 'Name', 'Kind', 'Version', 'Source' }
        'Server' { 'Name', 'State', 'Address range', 'Description' }
        'Scope' { 'Contents of Scope', '', '', '' }
        'Pool' { 'Start IP Address', 'End IP Address', 'Description', '' }
        'Leases' { 'Client IP Address', 'Name', 'Lease Expiration', 'Unique ID' }
        'Reservations' { 'Reservation', 'Name', 'Unique ID', 'Description' }
        default { 'Option Name', 'Value', 'Level', '' }
    }
    , [string[]]@(foreach ($each in $names) { if ($each) { Get-OADUCText $each } else { '' } })
}

# The rows of the list for a node of the tree, from what was read for it ($Data: Scopes, Leases,
# Reservations, Options).
function Get-OADUCDhcpRow {
    [CmdletBinding()]
    [OutputType([AvaloniaDhcpRow])]
    param([Parameter(Mandatory)] [hashtable]$Tag, [hashtable]$Data = @{})

    $row = {
        param([string]$Icon, [string]$Name, [string]$Kind, [object]$Item, [string]$Column1, [string]$Column2, [string]$Column3)
        [AvaloniaDhcpRow]@{ IconData = Get-OADUCIconData -Name $Icon; IconBrush = $script:OADUCIconBrush[$Icon]; Name = $Name; Kind = $Kind; Item = $Item; Column1 = $Column1; Column2 = $Column2; Column3 = $Column3 }
    }
    switch ($Tag.Kind) {
        'Root' {
            foreach ($server in @($Tag.Servers)) { & $row 'server' $server.Name 'Server' $server (Get-OADUCDhcpServerKindText -DhcpServer $server) $server.Version $server.Source }
        }
        'Server' {
            foreach ($scope in @($Data.Scopes)) {
                $each = & $row 'folder' (Get-OADUCDhcpScopeHeader -Scope $scope) 'Scope' $scope (Get-OADUCText $scope.State) "$($scope.StartRange) - $($scope.EndRange)" $scope.Description
                if ($scope.State -eq 'Inactive') { $each.Opacity = 0.55 }
                $each
            }
            & $row 'settings' (Get-OADUCText 'Server Options') 'Folder' 'ServerOptions'
        }
        'Scope' {
            & $row 'library' (Get-OADUCText 'Address Pool') 'Folder' 'Pool'
            & $row 'desktop' (Get-OADUCText 'Address Leases') 'Folder' 'Leases'
            & $row 'lock-closed' (Get-OADUCText 'Reservations') 'Folder' 'Reservations'
            & $row 'settings' (Get-OADUCText 'Scope Options') 'Folder' 'ScopeOptions'
        }
        'Pool' {
            $scope = $Tag.Scope
            if ($scope.StartRange) { & $row 'library' $scope.StartRange 'Range' ([OADUCDhcpRange]::new($scope.StartRange, $scope.EndRange)) $scope.EndRange (Get-OADUCText 'Address range for distribution') }
            foreach ($each in @($scope.Exclusions)) { & $row 'delete' $each.StartAddress 'Exclusion' $each $each.EndAddress (Get-OADUCText 'IP addresses excluded from distribution') }
        }
        'Leases' {
            $now = [datetime]::Now
            foreach ($lease in @($Data.Leases)) {
                $expires = switch ($lease.State) {
                    'Reserved' { Get-OADUCText 'Reservation (inactive)' }
                    'Declined' { Get-OADUCText 'Declined (BAD_ADDRESS)' }
                    default {
                        if ($null -eq $lease.Expires) { Get-OADUCText 'Unlimited' }
                        elseif ($lease.State -eq 'Expired' -or $lease.Expires -lt $now) { Get-OADUCText '{0} (expired)' ([datetime]$lease.Expires).ToString('g') }
                        else { ([datetime]$lease.Expires).ToString('g') }
                    }
                }
                $each = & $row 'desktop' $lease.IPAddress 'Lease' $lease $lease.HostName $expires $lease.ClientId
                if ($lease.State -in 'Expired', 'Declined') { $each.Opacity = 0.55 }
                $each
            }
        }
        'Reservations' {
            foreach ($reservation in @($Data.Reservations)) { & $row 'desktop' $reservation.IPAddress 'Reservation' $reservation $reservation.Name $reservation.ClientId $reservation.Description }
        }
        default {
            foreach ($option in @($Data.Options)) {
                & $row 'settings' ('{0:000} {1}' -f $option.OptionId, (Get-OADUCText $option.Name)) 'Option' $option (@($option.Value) -join ', ') (Get-OADUCText $option.Level)
            }
        }
    }
}

# What the line under the title of the list says of a node: the server, its kind and version; a
# scope, its network and range; else where the node is.
function Get-OADUCDhcpNodeSummary {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [hashtable]$Tag)

    switch ($Tag.Kind) {
        'Root' { Get-OADUCText '{0} DHCP server(s)' @($Tag.Servers).Count }
        'Server' { (@((Get-OADUCDhcpServerKindText -DhcpServer $Tag.Server), $Tag.Server.Version, $Tag.Server.Source) | Where-Object { $_ }) -join ' - ' }
        'Reservation' { "$($Tag.Server.Name) - $(Get-OADUCDhcpScopeHeader -Scope $Tag.Scope) - $($Tag.Reservation.IPAddress) $($Tag.Reservation.ClientId)" }
        'ServerOptions' { $Tag.Server.Name }
        default {
            $scope = $Tag.Scope
            $text = "$($Tag.Server.Name) - $($scope.ScopeId)/$($scope.PrefixLength)"
            if ($Tag.Kind -eq 'Scope') { $text = "$text - $(Get-OADUCText 'Lease duration: {0}' (Format-OADUCDhcpDuration -Duration $scope.LeaseDuration)) - $(Get-OADUCText $scope.State)" }
            $text
        }
    }
}

# A lease duration as the DHCP console writes it: 8 days, 4 hours, 30 minutes.
function Format-OADUCDhcpDuration {
    [CmdletBinding()]
    [OutputType([string])]
    param([timespan]$Duration)

    $parts = @(
        if ($Duration.Days) { Get-OADUCText '{0} day(s)' $Duration.Days }
        if ($Duration.Hours) { Get-OADUCText '{0} hour(s)' $Duration.Hours }
        if ($Duration.Minutes) { Get-OADUCText '{0} minute(s)' $Duration.Minutes }
    )
    if (-not $parts.Count) { return Get-OADUCText '{0} second(s)' ([int]$Duration.TotalSeconds) }
    $parts -join ', '
}
