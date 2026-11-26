<#
    What the account of the console manages, as HGPM shows it: every account sees the whole domain,
    as in Active Directory Users and Computers; what it does not manage is greyed and read only, or
    not shown with View.ShowUnmanaged = $false (the containers above what it manages then shown
    greyed, as the path to it).

    Read from the permissions: an object is managed when an entry of its DACL that applies to it
    gives the account (its SID, or one of its groups as tokenGroups gives them) a right that changes
    it: delete, write, a validated write, an extended right, the permissions, the owner, Full
    control. A container is managed when one of its entries gives such a right on it or
    on the objects below it (the users delegated to a helpdesk). The entries of Everyone and
    Authenticated Users are not counted, nor Change Password (everyone changes their own). An
    administrator of the domain manages everything, and so does a directory in memory unless it is
    shown as an account sees it (its ManagerSids).
#>

# The rights that change something: create and delete child objects, a validated write, write a
# property, delete a subtree, an extended right, delete, modify the permissions, the owner, and the
# generic Full control and Write.
$script:OADUCManageMask = [long]0x500D016B
$script:OADUCChangePasswordGuid = [guid]'ab721a53-1e2f-11d0-9819-00aa0040529b'
# The links of the Group Policy (gPLink, gPOptions): a domain, an organizational unit or a site has
# them, not an object; their delegation (Manage Group Policy links) changes no object below.
$script:OADUCContainerOnlyAttribute = @([guid]'f30e3bbe-9ff0-11d1-b603-0000f80367c1', [guid]'f30e3bbf-9ff0-11d1-b603-0000f80367c1')

# The account (its SIDs) manages the object or the container of this security descriptor ($Class:
# the GUID of its class; $Self: the object is the account itself, its entries for SELF count).
function Test-OADUCManagedDescriptor {
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)] [OADUCSecurityDescriptor]$Descriptor,
        [Parameter(Mandatory)] [AllowEmptyCollection()] [string[]]$Sid,
        [guid]$Class = [guid]::Empty,
        [bool]$Container,
        [switch]$Self
    )

    foreach ($ace in @($Descriptor.Dacl)) {
        if (-not $ace -or -not $ace.IsKnown() -or $ace.IsDeny()) { continue }
        $mine = $Sid -contains $ace.Sid -or ($Self -and $ace.Sid -eq 'S-1-5-10')
        if (-not $mine) { continue }
        $rights = [long]$ace.Mask -band $script:OADUCManageMask
        # An object: creating or deleting objects below it is not changing it (the computers a
        # helpdesk may create in its unit).
        if (-not $Container) { $rights = $rights -band (-bnot [long]0x3) }
        if (-not $rights) { continue }
        # Change Password alone: everyone may change their own.
        if ($rights -eq 0x100 -and $ace.ObjectType -eq $script:OADUCChangePasswordGuid) { continue }
        # A container: managed by an entry for it or for the objects below it.
        if ($Container) { return $true }
        if ($ace.Flags -band [OADUCAce]::InheritOnly) { continue }
        if ($script:OADUCContainerOnlyAttribute -contains $ace.ObjectType) { continue }
        if ($ace.InheritedObjectType -ne [guid]::Empty -and $ace.InheritedObjectType -ne $Class) { continue }
        return $true
    }
    $false
}

# The SIDs of the account a directory is read with (its own first, then its groups, as tokenGroups
# gives them), for what it manages; left unset when they cannot be read (nothing greyed: the domain
# controller decides).
function Set-OADUCDirectoryManager {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'The properties of a directory in memory.')]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [Parameter(Mandatory)] $Connection,
        [Parameter(Mandatory)] [string]$DomainDistinguishedName,
        [Parameter(Mandatory)] [string]$Account
    )

    try {
        # One list: the function gives its SIDs as one object.
        [string[]]$sids = Get-OADUCAccountGroupSid -Connection $Connection -DomainDistinguishedName $DomainDistinguishedName -Account $Account
    } catch {
        Write-Verbose "The groups of $Account are not read: $($_.Exception.GetBaseException().Message)"
        return
    }
    if (-not $sids.Count) { return }
    $Directory.AccountSid = $sids[0]
    $Directory.ManagerSids = $sids
}

# The SIDs an account of a directory in memory has in its token: its own, those of its groups (and
# of the groups of its groups), its primary group; for a directory in memory shown as this account
# sees it.
function Get-OADUCMemoryManagerSid {
    [CmdletBinding()]
    [OutputType([string[]])]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [Parameter(Mandatory)] [string]$Principal
    )

    $sid = Resolve-OADUCPrincipalSid -Directory $Directory -Principal $Principal
    $sids = [System.Collections.Generic.List[string]]::new()
    $sids.Add($sid)
    $dn = $Directory.FindDistinguishedNameBySid($sid)
    if (-not $dn) { return , [string[]]$sids }
    $account = $Directory.FindObject($dn)
    $queue = [System.Collections.Generic.Queue[string]]::new()
    foreach ($group in @($account.MemberOf)) { if ($group) { $queue.Enqueue($group) } }
    if ($account.PSObject.Properties['PrimaryGroupId'] -and $account.PrimaryGroupId -and $sid -match '^(S-1-5-21-\d+-\d+-\d+)-\d+$') {
        $primary = $Directory.FindDistinguishedNameBySid("$($Matches[1])-$($account.PrimaryGroupId)")
        if ($primary) { $queue.Enqueue($primary) }
    }
    $seen = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    while ($queue.Count) {
        $next = $queue.Dequeue()
        if (-not $seen.Add($next)) { continue }
        $group = try { $Directory.FindObject($next) } catch { $null }
        if (-not $group) { continue }
        if ($group.ObjectSid -and -not $sids.Contains($group.ObjectSid)) { $sids.Add($group.ObjectSid) }
        foreach ($above in @($group.MemberOf)) { if ($above) { $queue.Enqueue($above) } }
    }
    , [string[]]$sids
}

# The item is the account of the console itself (the first of its SIDs): its entries for SELF are
# its own; not those of its groups.
function Test-OADUCAccountItem {
    [CmdletBinding()]
    [OutputType([bool])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [object]$Item)

    $Item.PSObject.Properties['ObjectSid'] -and $Item.ObjectSid -and @($Directory.ManagerSids).Count -and $Item.ObjectSid -eq @($Directory.ManagerSids)[0]
}

# The class of each item of a list, as a GUID, found once for each class.
function Get-OADUCItemClassGuid {
    [CmdletBinding()]
    [OutputType([guid])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [object]$Item, [Parameter(Mandatory)] [hashtable]$Known)

    $class = Get-OADUCItemClass -Item $Item
    if (-not $Known.ContainsKey($class)) { $Known[$class] = try { Find-OADUCSchemaGuid -Directory $Directory -Name $class -Kind Class } catch { [guid]::Empty } }
    $Known[$class]
}

# Whether the account of a directory in memory, as ManagerSids gives it, manages each item.
function Read-OADUCMemoryManagedState {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [AllowEmptyCollection()] [object[]]$Item)

    $classes = @{}
    foreach ($each in $Item) {
        $descriptor = Get-OADUCMemorySecurityDescriptor -Directory $Directory -DistinguishedName $each.DistinguishedName
        $each.IsManaged = Test-OADUCManagedDescriptor -Descriptor $descriptor -Sid $Directory.ManagerSids -Class (Get-OADUCItemClassGuid -Directory $Directory -Item $each -Known $classes) `
            -Container ($each -is [OADUCContainer]) -Self:(Test-OADUCAccountItem -Directory $Directory -Item $each)
        $each.ManagedKnown = $true
    }
}

# The DACLs of the objects of a container, read in one search (paged): by DN.
function Read-OADUCLdapChildDescriptor {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] $Connection, [Parameter(Mandatory)] [string]$SearchBase)

    $found = [hashtable]::new([System.StringComparer]::OrdinalIgnoreCase)
    $request = [System.DirectoryServices.Protocols.SearchRequest]::new($SearchBase, '(objectClass=*)', 'OneLevel', 'nTSecurityDescriptor')
    [void]$request.Controls.Add([System.DirectoryServices.Protocols.SecurityDescriptorFlagControl]::new([System.DirectoryServices.Protocols.SecurityMasks]::Dacl))
    $page = [System.DirectoryServices.Protocols.PageResultRequestControl]::new(500)
    [void]$request.Controls.Add($page)
    do {
        $response = $Connection.SendRequest($request)
        foreach ($entry in $response.Entries) {
            $value = $entry.Attributes['nTSecurityDescriptor']
            if ($value) { try { $found[$entry.DistinguishedName] = [OADUCSecurityDescriptor]::Parse([byte[]]$value.GetValues([byte[]])[0]) } catch { Write-Verbose "The DACL of $($entry.DistinguishedName) is not read." } }
        }
        $cookie = ($response.Controls | Where-Object { $_ -is [System.DirectoryServices.Protocols.PageResultResponseControl] } | Select-Object -First 1).Cookie
        $page.Cookie = $cookie
    } while ($cookie -and $cookie.Length)
    $found
}

# Whether the account of the directory, as ManagerSids gives it, manages each item: the DACLs of
# the items of a container read in one search, the others one by one. An item whose DACL cannot be
# read is not greyed: the domain controller decides.
function Read-OADUCLdapManagedState {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [OADUCLdapDirectory]$Directory, [Parameter(Mandatory)] [AllowEmptyCollection()] [object[]]$Item)

    $classes = @{}
    $connection = New-OADUCDirectoryConnection -Directory $Directory
    try {
        foreach ($group in @($Item | Group-Object { [OADUCDirectory]::GetParentDistinguishedName($_.DistinguishedName) })) {
            $descriptors = if ($group.Count -gt 1 -and $group.Name) { try { Read-OADUCLdapChildDescriptor -Connection $connection -SearchBase $group.Name } catch { @{} } } else { @{} }
            foreach ($each in $group.Group) {
                $descriptor = $descriptors[$each.DistinguishedName]
                if (-not $descriptor) { $descriptor = try { Get-OADUCDomainSecurityDescriptor -Connection $connection -DistinguishedName $each.DistinguishedName } catch { $null } }
                $each.IsManaged = if ($descriptor) {
                    Test-OADUCManagedDescriptor -Descriptor $descriptor -Sid $Directory.ManagerSids -Class (Get-OADUCItemClassGuid -Directory $Directory -Item $each -Known $classes) `
                        -Container ($each -is [OADUCContainer]) -Self:(Test-OADUCAccountItem -Directory $Directory -Item $each)
                } else { $true }
                $each.ManagedKnown = $true
            }
        }
    } finally {
        $connection.Dispose()
    }
}

# A container, or one below it, is managed: the path to what the account manages.
function Test-OADUCManagedBelow {
    [CmdletBinding()]
    [OutputType([bool])]
    param([Parameter(Mandatory)] [OADUCContainer]$Container)

    if ($Container.IsManaged) { return $true }
    foreach ($child in $Container.Children) { if (Test-OADUCManagedBelow -Container $child) { return $true } }
    $false
}
