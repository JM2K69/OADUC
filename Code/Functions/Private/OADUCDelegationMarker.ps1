<#
    Where the delegations are, for the console of the users and computers (Start-OADUCUsersWindow):
    for each container, what it delegates in a marker. Its entries are the roles of the domain and the
    tasks of the Delegation of Control Wizard it gives (Read-OADUCContainerDelegation), granted or
    partial (a role partial only by tasks granted in full said as these tasks: the console of the
    delegation says its drift), and the other permissions set on it for an account of a domain that no role nor task
    names: an account whose RID is 1000 or more, not a group of the domain (Domain Admins...) nor a
    well-known or builtin account, which the containers are given by default. The marker says its
    state (Partial when an entry is partial, else Granted) and the text of its tooltip; it is shown
    as a shield on the icon of the container in the tree and the list, by the page Delegation of its
    properties, and by the button Delegated OUs of the header, which keeps in the tree only the
    containers that delegate and the path to them.
#>

# The colour of the shield of a container that delegates: green when granted, orange when partial.
$script:OADUCDelegationBrush = @{ Granted = '#107C10'; Partial = '#CA5010' }

# The markers of the containers of $Directory that delegate (all of them, or those of $Container),
# by DN: DistinguishedName, State (Granted, Partial), Entries (as Read-OADUCContainerDelegation gives
# them, with Kind Other for the other permissions and their entries in Aces), Text (the tooltip).
function Get-OADUCDelegationMarker {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [object[]]$Container)

    $source = if ($PSBoundParameters.ContainsKey('Container')) { $Container } else { $Directory.GetContainers() }
    $containers = @($source | Where-Object { $_ -is [OADUCContainer] -and $_.Kind -ne [OADUCContainerKind]::Builtin })
    $markers = [hashtable]::new([System.StringComparer]::OrdinalIgnoreCase)
    if (-not $containers.Count) { return $markers }
    $nameCache = @{}
    $descriptors = Get-OADUCDescriptorMap -Directory $Directory -Item $containers
    # A partial role whose entries are those of tasks granted in full: the tasks say them.
    $entries = @(Read-OADUCContainerDelegation -Directory $Directory -Container $containers -NameCache $nameCache -TaskTemplate (Get-OADUCDelegationTemplate -Directory $Directory) -DescriptorMap $descriptors -PreferTask)
    $byContainer = [hashtable]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($entry in $entries) {
        if (-not $byContainer.ContainsKey($entry.DistinguishedName)) { $byContainer[$entry.DistinguishedName] = [System.Collections.Generic.List[object]]::new() }
        $byContainer[$entry.DistinguishedName].Add($entry)
    }
    # The other permissions: the own allow entries of an account no role nor task names there.
    $others = @{}
    foreach ($container in $containers) {
        $descriptor = $descriptors[$container.DistinguishedName]
        if (-not $descriptor) { continue }
        $named = @(if ($byContainer.ContainsKey($container.DistinguishedName)) { $byContainer[$container.DistinguishedName] | ForEach-Object Sid })
        $own = @($descriptor.Dacl | Where-Object { $_ -and -not ($_.Flags -band [OADUCAce]::Inherited) -and -not $_.IsDeny() -and (Test-OADUCDelegatedAccountSid -Sid $_.Sid) -and $named -notcontains $_.Sid })
        foreach ($group in @($own | Group-Object Sid)) { $others["$($container.DistinguishedName)|$($group.Name)"] = @{ Container = $container; Sid = $group.Name; Aces = [OADUCAce[]]@($group.Group) } }
    }
    if ($others.Count) {
        $names = Resolve-OADUCSidNameCache -Directory $Directory -Sid ([string[]]@($others.Values | ForEach-Object { $_.Sid })) -Cache $nameCache
        foreach ($other in $others.Values) {
            $dn = $other.Container.DistinguishedName
            if (-not $byContainer.ContainsKey($dn)) { $byContainer[$dn] = [System.Collections.Generic.List[object]]::new() }
            $byContainer[$dn].Add([pscustomobject]@{
                    Kind = 'Other'; Name = 'Other permissions'; Text = Get-OADUCText 'Other permissions'; Principal = $(if ($names[$other.Sid]) { $names[$other.Sid] } else { $other.Sid }); Sid = $other.Sid
                    State = 'Granted'; Missing = 0; DistinguishedName = $dn; Container = $other.Container; IsManaged = $other.Container.IsManaged
                    CanDelegate = Test-OADUCDelegationAllowed -Item $other.Container; Aces = $other.Aces
                })
        }
    }
    foreach ($dn in $byContainer.Keys) {
        $here = @($byContainer[$dn] | Sort-Object -Property Principal, Kind, Text)
        $markers[$dn] = [pscustomobject]@{
            DistinguishedName = $dn; Entries = $here; Text = Format-OADUCDelegationMarkerText -Entry $here
            State = $(if (@($here | Where-Object State -EQ 'Partial').Count) { 'Partial' } else { 'Granted' })
        }
    }
    $markers
}

# An account a container is delegated to by hand: of a domain (S-1-5-21-...), its RID 1000 or more.
function Test-OADUCDelegatedAccountSid {
    [CmdletBinding()]
    [OutputType([bool])]
    param([AllowEmptyString()] [string]$Sid)

    [bool]($Sid -match '^S-1-5-21-\d+-\d+-\d+-(\d+)$' -and [long]$Matches[1] -ge 1000)
}

# The tooltip of a marker: Delegated to, then each account and what it is given (a role, a task,
# the other permissions; partial ones said with what they miss).
function Format-OADUCDelegationMarkerText {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [object[]]$Entry)

    $lines = foreach ($principal in @($Entry | Group-Object Principal | Sort-Object Name)) {
        $given = foreach ($each in $principal.Group) {
            $text = if ($each.Kind -eq 'Role') { Get-OADUCText '{0} (role)' $each.Text } else { $each.Text }
            if ($each.State -eq 'Partial') { Get-OADUCText '{0} (partial: {1} missing)' $text $each.Missing } else { $text }
        }
        Get-OADUCText '{0}: {1}' $principal.Name (@($given) -join '; ')
    }
    (@(Get-OADUCText 'Delegated to:') + @($lines)) -join [System.Environment]::NewLine
}

# The DNs of the containers that delegate and of those on the path to them (the domain up to them):
# the tree of Delegated OUs.
function Get-OADUCDelegationPath {
    [CmdletBinding()]
    [OutputType([System.Collections.Generic.HashSet[string]])]
    param([Parameter(Mandatory)] [AllowNull()] [hashtable]$Marker, [Parameter(Mandatory)] [string]$DomainDistinguishedName)

    $path = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    if (-not $Marker) { return , $path }
    foreach ($dn in $Marker.Keys) {
        $current = $dn
        while ($current -and $path.Add($current) -and -not [string]::Equals($current, $DomainDistinguishedName, [System.StringComparison]::OrdinalIgnoreCase)) {
            $current = [OADUCDirectory]::GetParentDistinguishedName($current)
        }
    }
    , $path
}

# The entries of a role, a task or the other permissions of an entry of a marker, for its account:
# those to grant again, or to take back.
function Get-OADUCDelegationEntryAce {
    [CmdletBinding()]
    [OutputType([OADUCAce])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [object]$Entry)

    switch ($Entry.Kind) {
        'Role' { Get-OADUCDelegationRoleAce -Directory $Directory -Role (Get-OADUCDelegationRoleByName -Name $Entry.Name) -Sid $Entry.Sid }
        'Other' { $Entry.Aces }
        default { Get-OADUCDelegationAce -Directory $Directory -Task $Entry.Name -Sid $Entry.Sid }
    }
}
