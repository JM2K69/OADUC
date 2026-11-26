<#
    The changes of the permissions of an object, as Advanced Security Settings of Active Directory
    Users and Computers makes them: entries added or removed (set on the object, the denied ones
    first), another owner, the inheritance of the permissions of its container disabled (its
    inherited entries kept as its own, or removed) or enabled again. Over LDAP the DACL is written
    without its inherited entries (the domain controller computes them again), then each change goes
    to the audit log; in memory the permissions of the item change.
#>

# Two entries are the same: their type, what they apply to, their rights, their account and what
# they are for (an inherited one and its copy set on the object are the same).
function Test-OADUCSameAce {
    [CmdletBinding()]
    [OutputType([bool])]
    param([Parameter(Mandatory)] [OADUCAce]$Left, [Parameter(Mandatory)] [OADUCAce]$Right)

    $Left.IsKnown() -and $Right.IsKnown() -and $Left.Type -eq $Right.Type -and ($Left.Flags -band 0x0F) -eq ($Right.Flags -band 0x0F) -and
    $Left.Mask -eq $Right.Mask -and $Left.Sid -eq $Right.Sid -and $Left.ObjectType -eq $Right.ObjectType -and $Left.InheritedObjectType -eq $Right.InheritedObjectType
}

# An entry as one set on the object: not inherited.
function Copy-OADUCOwnAce {
    [CmdletBinding()]
    [OutputType([OADUCAce])]
    param([Parameter(Mandatory)] [OADUCAce]$Ace)

    $own = [OADUCAce]::new($Ace.Type, [byte]($Ace.Flags -band 0xEF), $Ace.Mask, $Ace.Sid, $Ace.ObjectType)
    $own.InheritedObjectType = $Ace.InheritedObjectType
    $own
}

# The entry is the protection from accidental deletion of Active Directory Users and Computers:
# Everyone denied Delete and Delete subtree on the object.
function Test-OADUCProtectionAce {
    [CmdletBinding()]
    [OutputType([bool])]
    param([Parameter(Mandatory)] [OADUCAce]$Ace)

    $Ace.Type -eq [OADUCAce]::AccessDenied -and $Ace.Sid -eq $script:OADUCEveryoneSid -and $Ace.Mask -eq $script:OADUCDeleteMask -and -not ($Ace.Flags -band 0x0F)
}

# What the audit log keeps of an entry: its account (by name and SID) and the entry in SDDL.
function Get-OADUCAceAuditDetail {
    [CmdletBinding()]
    [OutputType([System.Collections.Specialized.OrderedDictionary])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [OADUCAce]$Ace)

    $principal = try { $Directory.ResolveSidNames(@($Ace.Sid))[$Ace.Sid] } catch { $Ace.Sid }
    [ordered]@{ Principal = $principal; Sid = $Ace.Sid; Type = $(if ($Ace.IsDeny()) { 'Deny' } else { 'Allow' }); Entry = $Ace.ToSddl() }
}

# Why the domain controller refused a change of the permissions of $Name: the message of LDAP made
# readable, or the one already said.
function Get-OADUCPermissionChangeError {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [System.Management.Automation.ErrorRecord]$ErrorRecord,
        [Parameter(Mandatory)] [string]$Change,
        [OADUCLdapDirectory]$Directory
    )

    if ($ErrorRecord.Exception.GetBaseException().PSObject.Properties['Response']) { return Get-OADUCLdapChangeErrorMessage -ErrorRecord $ErrorRecord -Change $Change -Directory $Directory }
    $ErrorRecord.Exception.GetBaseException().Message
}

# The permissions of an item of a directory in memory, ready to change: its own entries read once.
function Get-OADUCMemorySecurity {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [object]$Item)

    if (-not $Item.MemorySecurity) { $Item.MemorySecurity = @{ Owner = ''; InheritanceDisabled = $false; Permissions = @(); Aces = $null } }
    # Turns the entries described into ACEs, once.
    $null = Get-OADUCMemoryExplicitAce -Directory $Directory -Item $Item
    $Item.MemorySecurity
}

# Entries added to or removed from those an item of a directory in memory has as its own: the
# protection from accidental deletion as the directory keeps it. The number changed.
function Set-OADUCMemoryPermission {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Private: the commands that call it support -WhatIf.')]
    [OutputType([int])]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [Parameter(Mandatory)] [object]$Item,
        [Parameter(Mandatory)] [OADUCAce[]]$Ace,
        [Parameter(Mandatory)] [ValidateSet('Add', 'Remove')] [string]$Change
    )

    $security = Get-OADUCMemorySecurity -Directory $Directory -Item $Item
    $count = 0
    foreach ($entry in $Ace) {
        if (Test-OADUCProtectionAce -Ace $entry) {
            if ($Change -eq 'Add' -and -not $Item.IsProtected) { $Item.IsProtected = $true; $count++ }
            elseif ($Change -eq 'Remove' -and $Item.IsProtected) { $Item.IsProtected = $false; $count++ }
            continue
        }
        $same = @($security.Aces | Where-Object { Test-OADUCSameAce -Left $_ -Right $entry })
        if ($Change -eq 'Add') {
            if ($same.Count) { continue }
            $security.Aces.Add((Copy-OADUCOwnAce -Ace $entry))
            $count++
        } else {
            foreach ($found in $same) { $null = $security.Aces.Remove($found); $count++ }
        }
    }
    $count
}

# The inheritance of an item of a directory in memory enabled, or disabled: its inherited entries
# kept as its own with $KeepInherited.
function Set-OADUCMemoryInheritance {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Private: the commands that call it support -WhatIf.')]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [Parameter(Mandatory)] [object]$Item,
        [Parameter(Mandatory)] [bool]$Enabled,
        [bool]$KeepInherited
    )

    $security = Get-OADUCMemorySecurity -Directory $Directory -Item $Item
    if ($Enabled -or $security.InheritanceDisabled) { $security.InheritanceDisabled = -not $Enabled; return }
    if ($KeepInherited) {
        $descriptor = Get-OADUCMemorySecurityDescriptor -Directory $Directory -DistinguishedName $Item.DistinguishedName
        foreach ($ace in @($descriptor.Dacl | Where-Object { $_.Flags -band [OADUCAce]::Inherited })) {
            if (@($security.Aces | Where-Object { Test-OADUCSameAce -Left $_ -Right $ace }).Count) { continue }
            $security.Aces.Add((Copy-OADUCOwnAce -Ace $ace))
        }
    }
    $security.InheritanceDisabled = $true
}

# Entries added to or removed from those an object of the domain controller has as its own (its
# DACL written without the inherited ones), then each one to the audit log. The number changed.
function Set-OADUCLdapPermission {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Private: the commands that call it support -WhatIf.')]
    [OutputType([int])]
    param(
        [Parameter(Mandatory)] [OADUCLdapDirectory]$Directory,
        [Parameter(Mandatory)] [object]$Item,
        [Parameter(Mandatory)] [OADUCAce[]]$Ace,
        [Parameter(Mandatory)] [ValidateSet('Add', 'Remove')] [string]$Change
    )

    $changed = [System.Collections.Generic.List[OADUCAce]]::new()
    $connection = New-OADUCDirectoryConnection -Directory $Directory
    try {
        $descriptor = Get-OADUCDomainSecurityDescriptor -Connection $connection -DistinguishedName $Item.DistinguishedName
        $explicit = Get-OADUCExplicitDescriptor -Descriptor $descriptor
        foreach ($entry in $Ace) {
            $same = @($explicit.Dacl | Where-Object { Test-OADUCSameAce -Left $_ -Right $entry })
            if ($Change -eq 'Add') {
                if ($same.Count) { continue }
                $own = Copy-OADUCOwnAce -Ace $entry
                $explicit.AddAce($own)
                $changed.Add($own)
            } else {
                foreach ($found in $same) { $null = $explicit.Dacl.Remove($found); $changed.Add($found) }
            }
        }
        if ($changed.Count) { Set-OADUCDomainDacl -Connection $connection -DistinguishedName $Item.DistinguishedName -Descriptor $explicit -Name $Item.Name }
    } catch {
        Write-OADUCLogEntry -Level Error -Source 'LDAP' -Message "The permissions of $($Item.DistinguishedName) cannot be changed on $($Directory.Server)." -ErrorRecord $_
        throw (Get-OADUCPermissionChangeError -ErrorRecord $_ -Change "The change of the permissions of $($Item.Name)" -Directory $Directory)
    } finally {
        $connection.Dispose()
    }
    $class = Get-OADUCItemClass -Item $Item
    foreach ($entry in $changed) {
        Write-OADUCAuditEntry -Directory $Directory -Action $(if ($Change -eq 'Add') { 'AddPermission' } else { 'RemovePermission' }) -Target $Item.DistinguishedName `
            -ObjectClass $class -ObjectName $Item.Name -Details (Get-OADUCAceAuditDetail -Directory $Directory -Ace $entry)
    }
    $changed.Count
}

# Another owner for an object of the domain controller (only its owner written), then the audit log.
function Set-OADUCLdapOwner {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Private: the commands that call it support -WhatIf.')]
    param(
        [Parameter(Mandatory)] [OADUCLdapDirectory]$Directory,
        [Parameter(Mandatory)] [object]$Item,
        [Parameter(Mandatory)] [string]$Sid
    )

    $connection = New-OADUCDirectoryConnection -Directory $Directory
    try {
        $descriptor = Get-OADUCDomainSecurityDescriptor -Connection $connection -DistinguishedName $Item.DistinguishedName
        $before = $descriptor.Owner
        if ($before -eq $Sid) { return }
        $descriptor.Owner = $Sid
        $request = [System.DirectoryServices.Protocols.ModifyRequest]::new($Item.DistinguishedName,
            [System.DirectoryServices.Protocols.DirectoryAttributeOperation]::Replace, 'nTSecurityDescriptor', [byte[]]$descriptor.ToBytes())
        [void]$request.Controls.Add([System.DirectoryServices.Protocols.SecurityDescriptorFlagControl]::new([System.DirectoryServices.Protocols.SecurityMasks]::Owner))
        [void]$connection.SendRequest($request)
    } catch {
        Write-OADUCLogEntry -Level Error -Source 'LDAP' -Message "The owner of $($Item.DistinguishedName) cannot be changed on $($Directory.Server)." -ErrorRecord $_
        throw (Get-OADUCPermissionChangeError -ErrorRecord $_ -Change "The owner of $($Item.Name)" -Directory $Directory)
    } finally {
        $connection.Dispose()
    }
    $names = try { $Directory.ResolveSidNames(@($before, $Sid)) } catch { @{} }
    Write-OADUCAuditEntry -Directory $Directory -Action 'SetOwner' -Target $Item.DistinguishedName -ObjectClass (Get-OADUCItemClass -Item $Item) -ObjectName $Item.Name `
        -Details ([ordered]@{ Before = $(if ($names[$before]) { $names[$before] } else { $before }); BeforeSid = $before; After = $(if ($names[$Sid]) { $names[$Sid] } else { $Sid }); AfterSid = $Sid })
}

# The inheritance of an object of the domain controller enabled, or disabled: its inherited entries
# kept as its own with $KeepInherited, else removed; then the audit log.
function Set-OADUCLdapInheritance {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Private: the commands that call it support -WhatIf.')]
    param(
        [Parameter(Mandatory)] [OADUCLdapDirectory]$Directory,
        [Parameter(Mandatory)] [object]$Item,
        [Parameter(Mandatory)] [bool]$Enabled,
        [bool]$KeepInherited
    )

    $connection = New-OADUCDirectoryConnection -Directory $Directory
    try {
        $descriptor = Get-OADUCDomainSecurityDescriptor -Connection $connection -DistinguishedName $Item.DistinguishedName
        $protected = ($descriptor.Control -band [OADUCSecurityDescriptor]::DaclProtected) -ne 0
        if ($protected -ne $Enabled) { return }
        $explicit = Get-OADUCExplicitDescriptor -Descriptor $descriptor
        if ($Enabled) {
            $explicit.Control = [uint16]($explicit.Control -band (0xFFFF -bxor [OADUCSecurityDescriptor]::DaclProtected))
        } else {
            $explicit.Control = [uint16]($explicit.Control -bor [OADUCSecurityDescriptor]::DaclProtected)
            if ($KeepInherited) {
                foreach ($ace in @($descriptor.Dacl | Where-Object { $_.IsKnown() -and ($_.Flags -band [OADUCAce]::Inherited) })) {
                    if (@($explicit.Dacl | Where-Object { Test-OADUCSameAce -Left $_ -Right $ace }).Count) { continue }
                    $explicit.AddAce((Copy-OADUCOwnAce -Ace $ace))
                }
            }
        }
        Set-OADUCDomainDacl -Connection $connection -DistinguishedName $Item.DistinguishedName -Descriptor $explicit -Name $Item.Name
    } catch {
        Write-OADUCLogEntry -Level Error -Source 'LDAP' -Message "The inheritance of the permissions of $($Item.DistinguishedName) cannot be changed on $($Directory.Server)." -ErrorRecord $_
        throw (Get-OADUCPermissionChangeError -ErrorRecord $_ -Change "The inheritance of the permissions of $($Item.Name)" -Directory $Directory)
    } finally {
        $connection.Dispose()
    }
    Write-OADUCAuditEntry -Directory $Directory -Action 'SetInheritance' -Target $Item.DistinguishedName -ObjectClass (Get-OADUCItemClass -Item $Item) -ObjectName $Item.Name `
        -Details ([ordered]@{ InheritanceEnabled = $Enabled; KeepInherited = [bool]($KeepInherited -and -not $Enabled) })
}
