<#
    The security descriptor of an object of the directory, read and written over LDAP (the DACL
    only, its owner and group left as they are), and the protection from accidental deletion of
    Active Directory Users and Computers: an explicit ACE that denies Everyone "Delete" and "Delete
    subtree" on the object, and "Delete all child objects" on its container. From HGPM.
#>

# Everyone, and the rights an accidental deletion needs: Delete and Delete subtree on the object,
# Delete all child objects on its container.
$script:OADUCEveryoneSid = 'S-1-1-0'
$script:OADUCDeleteMask = [uint32]0x00010040
$script:OADUCDeleteChildMask = [uint32]0x00000002

# Security descriptor (owner, group, DACL) of an object of the directory.
function Get-OADUCDomainSecurityDescriptor {
    [CmdletBinding()]
    [OutputType([OADUCSecurityDescriptor])]
    param(
        [Parameter(Mandatory)] $Connection,
        [Parameter(Mandatory)] [string]$DistinguishedName
    )

    $request = [System.DirectoryServices.Protocols.SearchRequest]::new($DistinguishedName, '(objectClass=*)', 'Base', 'nTSecurityDescriptor')
    [void]$request.Controls.Add([System.DirectoryServices.Protocols.SecurityDescriptorFlagControl]::new([System.DirectoryServices.Protocols.SecurityMasks]'Owner,Group,Dacl'))
    $response = $Connection.SendRequest($request)
    if (-not $response.Entries.Count -or -not $response.Entries[0].Attributes['nTSecurityDescriptor']) {
        throw "The security descriptor of $DistinguishedName cannot be read."
    }
    [OADUCSecurityDescriptor]::Parse([byte[]]$response.Entries[0].Attributes['nTSecurityDescriptor'].GetValues([byte[]])[0])
}

# The descriptor without its inherited ACEs: the directory computes them again from the parent
# when the DACL is written.
function Get-OADUCExplicitDescriptor {
    [CmdletBinding()]
    [OutputType([OADUCSecurityDescriptor])]
    param([Parameter(Mandatory)] [OADUCSecurityDescriptor]$Descriptor)

    $explicit = [OADUCSecurityDescriptor]::Parse($Descriptor.ToBytes())
    for ($i = $explicit.Dacl.Count - 1; $i -ge 0; $i--) {
        if ($explicit.Dacl[$i].Flags -band [OADUCAce]::Inherited) { $explicit.Dacl.RemoveAt($i) }
    }
    $explicit
}

# Writes the DACL of an object of the directory; its owner and group stay as they are.
function Set-OADUCDomainDacl {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Private: the commands that call it support -WhatIf.')]
    param(
        [Parameter(Mandatory)] $Connection,
        [Parameter(Mandatory)] [string]$DistinguishedName,
        [Parameter(Mandatory)] [OADUCSecurityDescriptor]$Descriptor,
        # What the object is, for the access denied message
        [string]$Name = $DistinguishedName
    )

    $request = [System.DirectoryServices.Protocols.ModifyRequest]::new($DistinguishedName,
        [System.DirectoryServices.Protocols.DirectoryAttributeOperation]::Replace, 'nTSecurityDescriptor', [byte[]]$Descriptor.ToBytes())
    [void]$request.Controls.Add([System.DirectoryServices.Protocols.SecurityDescriptorFlagControl]::new([System.DirectoryServices.Protocols.SecurityMasks]::Dacl))
    try {
        [void]$Connection.SendRequest($request)
    } catch {
        $base = $_.Exception.GetBaseException()
        if ($base.PSObject.Properties['Response'] -and $base.Response.ResultCode -eq 'InsufficientAccessRights') {
            throw "The account cannot change the permissions of ${Name}: $($base.Message)"
        }
        throw
    }
}

# The object is protected from accidental deletion: an explicit ACE denies Everyone to delete it.
function Test-OADUCDeletionProtection {
    [CmdletBinding()]
    [OutputType([bool])]
    param([Parameter(Mandatory)] [OADUCSecurityDescriptor]$Descriptor)

    foreach ($ace in @($Descriptor.Dacl)) {
        if ($ace.IsKnown() -and $ace.Type -eq [OADUCAce]::AccessDenied -and -not ($ace.Flags -band [OADUCAce]::Inherited) -and
            $ace.Sid -eq $script:OADUCEveryoneSid -and ($ace.Mask -band $script:OADUCDeleteMask) -eq $script:OADUCDeleteMask) { return $true }
    }
    $false
}

# Protects an object of the directory from accidental deletion, or no longer, as Active Directory
# Users and Computers does: Everyone is denied "Delete" and "Delete subtree" on the object, and
# "Delete all child objects" on its container (without it, who may delete the children of the
# container would still delete it).
function Set-OADUCDomainDeletionProtection {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Private: the commands that call it support -WhatIf.')]
    param(
        [Parameter(Mandatory)] $Connection,
        [Parameter(Mandatory)] [string]$DistinguishedName,
        [Parameter(Mandatory)] [bool]$Protected,
        [string]$Name = $DistinguishedName
    )

    $descriptor = Get-OADUCDomainSecurityDescriptor -Connection $Connection -DistinguishedName $DistinguishedName
    if ((Test-OADUCDeletionProtection -Descriptor $descriptor) -eq $Protected) { return }
    $explicit = Get-OADUCExplicitDescriptor -Descriptor $descriptor
    for ($i = $explicit.Dacl.Count - 1; $i -ge 0; $i--) {
        $ace = $explicit.Dacl[$i]
        if ($ace.IsKnown() -and $ace.Type -eq [OADUCAce]::AccessDenied -and $ace.Sid -eq $script:OADUCEveryoneSid -and ($ace.Mask -band $script:OADUCDeleteMask)) {
            $ace.Mask = $ace.Mask -band -bnot $script:OADUCDeleteMask
            if (-not $ace.Mask) { $explicit.Dacl.RemoveAt($i) }
        }
    }
    if ($Protected) { $explicit.AddAce([OADUCAce]::new([OADUCAce]::AccessDenied, 0, $script:OADUCDeleteMask, $script:OADUCEveryoneSid, [guid]::Empty)) }
    Set-OADUCDomainDacl -Connection $Connection -DistinguishedName $DistinguishedName -Descriptor $explicit -Name $Name
    if (-not $Protected) { return }

    $container = [OADUCDirectory]::GetParentDistinguishedName($DistinguishedName)
    try {
        $parent = Get-OADUCDomainSecurityDescriptor -Connection $Connection -DistinguishedName $container
        $denied = @($parent.Dacl | Where-Object { $_.IsKnown() -and $_.Type -eq [OADUCAce]::AccessDenied -and -not ($_.Flags -band [OADUCAce]::Inherited) -and
                $_.Sid -eq $script:OADUCEveryoneSid -and ($_.Mask -band $script:OADUCDeleteChildMask) }).Count
        if (-not $denied) {
            $parentExplicit = Get-OADUCExplicitDescriptor -Descriptor $parent
            $parentExplicit.AddAce([OADUCAce]::new([OADUCAce]::AccessDenied, 0, $script:OADUCDeleteChildMask, $script:OADUCEveryoneSid, [guid]::Empty))
            Set-OADUCDomainDacl -Connection $Connection -DistinguishedName $container -Descriptor $parentExplicit -Name $container
        }
    } catch {
        Write-Warning "$Name is protected, but its container is not ($($_.Exception.GetBaseException().Message)): who may delete the objects of $container may still delete it."
    }
}
