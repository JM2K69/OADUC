<#
    The definitions of the DHCP options and the classes of the clients: the types of the values an
    option takes on each server, the checks made before a definition or a class is written, the
    standard options a server knows, and those of a server in memory.
#>

# The types of the values of an option: their code in the API of Windows (DHCP_OPTION_DATA_TYPE),
# their name in Kea and in ISC dhcpd; $null where the server has no such type.
$script:OADUCDhcpOptionType = [ordered]@{
    UInt8 = @{ Windows = 0; Kea = 'uint8'; Isc = 'unsigned integer 8' }
    UInt16 = @{ Windows = 1; Kea = 'uint16'; Isc = 'unsigned integer 16' }
    UInt32 = @{ Windows = 2; Kea = 'uint32'; Isc = 'unsigned integer 32' }
    UInt64 = @{ Windows = 3; Kea = $null; Isc = $null }
    Int8 = @{ Windows = $null; Kea = 'int8'; Isc = 'signed integer 8' }
    Int16 = @{ Windows = $null; Kea = 'int16'; Isc = 'signed integer 16' }
    Int32 = @{ Windows = $null; Kea = 'int32'; Isc = 'signed integer 32' }
    IPv4Address = @{ Windows = 4; Kea = 'ipv4-address'; Isc = 'ip-address' }
    String = @{ Windows = 5; Kea = 'string'; Isc = 'text' }
    Binary = @{ Windows = 6; Kea = 'binary'; Isc = 'string' }
    Encapsulated = @{ Windows = 7; Kea = $null; Isc = $null }
    IPv6Address = @{ Windows = 8; Kea = 'ipv6-address'; Isc = 'ip6-address' }
    Boolean = @{ Windows = $null; Kea = 'boolean'; Isc = 'boolean' }
    Fqdn = @{ Windows = $null; Kea = 'fqdn'; Isc = 'domain-name' }
    Record = @{ Windows = $null; Kea = 'record'; Isc = $null }
}

# The types of the fields of a Record (Kea).
$script:OADUCDhcpRecordFieldType = @('uint8', 'uint16', 'uint32', 'int8', 'int16', 'int32', 'boolean', 'ipv4-address', 'ipv6-address', 'ipv6-prefix', 'psid', 'string', 'fqdn', 'binary', 'tuple')

# The type of the values of an option by its code in the API of Windows.
function Get-OADUCDhcpOptionTypeName {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [int]$WindowsType)

    foreach ($name in $script:OADUCDhcpOptionType.Keys) { if ($script:OADUCDhcpOptionType[$name].Windows -eq $WindowsType) { return $name } }
    'Binary'
}

# The types a server takes for the definition of an option.
function Get-OADUCDhcpOptionTypeList {
    [CmdletBinding()]
    [OutputType([string[]])]
    param([Parameter(Mandatory)] [ValidateSet('Windows', 'Kea', 'Isc')] [string]$Kind)

    , [string[]]@($script:OADUCDhcpOptionType.Keys | Where-Object { $null -ne $script:OADUCDhcpOptionType[$_][$Kind] })
}

# What a class sends as bytes: its data given as text (ASCII) or as hexadecimal; the text kept when
# it is printable.
function ConvertTo-OADUCDhcpClassData {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([AllowEmptyString()] [string]$Data, [AllowEmptyString()] [string]$DataHex)

    if ("$DataHex".Trim()) {
        $digits = "$DataHex".Trim() -replace '^0x', '' -replace '[\s:.-]', ''
        if ($digits -notmatch '^[0-9a-fA-F]+$' -or $digits.Length % 2) { throw "$DataHex is not bytes in hexadecimal (4d-53-46-54, 0x4d534654)." }
        $bytes = [byte[]]@(for ($i = 0; $i -lt $digits.Length; $i += 2) { [System.Convert]::ToByte($digits.Substring($i, 2), 16) })
    } else {
        $bytes = [System.Text.Encoding]::ASCII.GetBytes("$Data")
        if ([System.Text.Encoding]::ASCII.GetString($bytes) -cne "$Data") { throw "The data of a class given as text is ASCII: give $Data in hexadecimal." }
    }
    if (-not $bytes.Count) { throw 'A class needs its data: what the clients send.' }
    if ($bytes.Count -gt 255) { throw 'The data of a class is 255 bytes at most.' }
    $printable = -not @($bytes | Where-Object { $_ -lt 0x20 -or $_ -gt 0x7e }).Count
    @{
        Data = if ($printable) { [System.Text.Encoding]::ASCII.GetString($bytes) } else { '' }
        DataHex = (@($bytes | ForEach-Object { $_.ToString('x2') }) -join '-')
        Bytes = $bytes
    }
}

# What is wrong in the definition of an option before it is written; $null when nothing is.
function Test-OADUCDhcpOptionDefinition {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer, [AllowNull()] [OADUCDhcpOptionDefinition]$Old, [Parameter(Mandatory)] [OADUCDhcpOptionDefinition]$New)

    $behavior = Get-OADUCDhcpServerBehavior -DhcpServer $DhcpServer
    if ($New.OptionId -lt 1 -or $New.OptionId -gt 254) { return "The code of an option is from 1 to 254, not $($New.OptionId)." }
    $name = "$($New.Name)"
    if (-not $name.Trim()) { return "The option $($New.OptionId) needs a name." }
    if ($name -match '[\x00-\x1f]') { return "The name of the option $($New.OptionId) holds a control character." }
    $types = Get-OADUCDhcpOptionTypeList -Kind $behavior
    if ($New.Type -notin $types) { return "The type of an option of $($DhcpServer.Name) is $($types -join ', '); not $($New.Type)." }
    if ($New.Type -eq 'Record') {
        if (-not @($New.RecordTypes).Count) { return "The option $($New.OptionId) is a Record: give the types of its fields." }
        foreach ($each in @($New.RecordTypes)) { if ($each -notin $script:OADUCDhcpRecordFieldType) { return "A field of a Record is $($script:OADUCDhcpRecordFieldType -join ', '); not $each." } }
    }
    if ($New.VendorClass) {
        if ($behavior -ne 'Windows') { return "The options of a vendor class are those of Windows: $($DhcpServer.Name) has none." }
        if (-not @($DhcpServer.ReadClasses() | Where-Object { $_.Type -eq 'Vendor' -and $_.Name -eq $New.VendorClass }).Count) { return "$($DhcpServer.Name) has no vendor class $($New.VendorClass)." }
    }
    if ($Old) {
        if ($New.OptionId -ne $Old.OptionId -or "$($New.VendorClass)" -ne "$($Old.VendorClass)") { return 'The code and the vendor class of a definition do not change: define another option.' }
        if ($New.Type -ne $Old.Type -or $New.Multiple -ne $Old.Multiple -or (@($New.RecordTypes) -join ',') -ne (@($Old.RecordTypes) -join ',')) { return "The type of the option $($Old.OptionId) does not change: delete it and define it again." }
        if ($Old.IsStandard -and $behavior -ne 'Windows') { return "The option $($Old.OptionId) ($($Old.Name)) is a standard option of $($DhcpServer.Name): it does not change." }
        if ($Old.IsStandard -and $New.Name -cne $Old.Name) { return "The option $($Old.OptionId) is a standard option: its name ($($Old.Name)) does not change." }
    }
    $others = @($DhcpServer.ReadOptionDefinitions() | Where-Object { [string]::Equals("$($_.VendorClass)", "$($New.VendorClass)", [System.StringComparison]::OrdinalIgnoreCase) -and (-not $Old -or $_.OptionId -ne $Old.OptionId) })
    $taken = @($others | Where-Object OptionId -EQ $New.OptionId)
    if ($taken.Count) { return "The option $($New.OptionId) is defined already ($($taken[0].Name))." }
    $named = @($others | Where-Object { [string]::Equals($_.Name, $name, [System.StringComparison]::OrdinalIgnoreCase) })
    if ($named.Count) { return "The option $($named[0].OptionId) is named $name already." }
    if ($behavior -eq 'Kea' -and $name -notmatch '^[a-zA-Z0-9_-]+$') { return "The name of an option of Kea is letters, digits, - and _: not $name." }
    if (@($New.DefaultValue | Where-Object { "$_".Trim() }).Count) {
        if ($behavior -ne 'Windows') { return "$($DhcpServer.Name) has no default value for an option: give its value with Set-OADUCDhcpOption." }
        try { $null = ConvertTo-OADUCDhcpOptionValue -Definition (ConvertTo-OADUCDhcpOptionCheck -Definition $New) -Value $New.DefaultValue } catch { return $_.Exception.Message }
    }
    $null
}

# What is wrong in where an option is given before it is written: the policy it belongs to (of its
# level, not of a reservation), its vendor class (where it is defined) and its user class (Windows);
# $null when nothing is.
function Test-OADUCDhcpOptionTarget {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer, [AllowNull()] [OADUCDhcpScope]$Scope, [Parameter(Mandatory)] [OADUCDhcpOption]$Option)

    $behavior = Get-OADUCDhcpServerBehavior -DhcpServer $DhcpServer
    if ($Option.PolicyName) {
        if ($Option.Level -eq 'Reservation') { return 'A reservation has no policies: give the option to the reservation, or to a policy of its scope.' }
        $policyScope = if ($Option.Level -eq 'Scope') { $Scope }
        if (-not @($DhcpServer.ReadPolicies($policyScope) | Where-Object Name -EQ $Option.PolicyName).Count) {
            return "$(if ($policyScope) { "The scope $($policyScope.ScopeId)" } else { "The server $($DhcpServer.Name)" }) has no policy $($Option.PolicyName)."
        }
    }
    if ($Option.VendorClass -or $Option.UserClass) {
        if ($behavior -ne 'Windows') { return "The options of a user or vendor class are those of Windows: $($DhcpServer.Name) gives its options to classes by its policies." }
        if ($Option.PolicyName) { return 'The options of a policy are given to the clients of its conditions: give them without a user or vendor class.' }
        $classes = @($DhcpServer.ReadClasses())
        if ($Option.VendorClass -and -not @($classes | Where-Object { $_.Type -eq 'Vendor' -and $_.Name -eq $Option.VendorClass }).Count) { return "$($DhcpServer.Name) has no vendor class $($Option.VendorClass)." }
        if ($Option.UserClass -and -not @($classes | Where-Object { $_.Type -eq 'User' -and $_.Name -eq $Option.UserClass }).Count) { return "$($DhcpServer.Name) has no user class $($Option.UserClass)." }
        if ($Option.VendorClass -and -not $DhcpServer.FindOptionDefinition($Option.OptionId, $Option.VendorClass)) { return "The vendor class $($Option.VendorClass) defines no option $($Option.OptionId)." }
    }
    $null
}

# The definition of an option as the checks of its values take it.
function ConvertTo-OADUCDhcpOptionCheck {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [OADUCDhcpOptionDefinition]$Definition)

    @{ Id = $Definition.OptionId; Name = $Definition.Name; Type = $Definition.Type; Multiple = $Definition.Multiple; RecordTypes = [string[]]@($Definition.RecordTypes) }
}

# What is wrong in a class before it is written; $null when nothing is.
function Test-OADUCDhcpClass {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer, [AllowNull()] [OADUCDhcpClass]$Old, [Parameter(Mandatory)] [OADUCDhcpClass]$New)

    $name = "$($New.Name)"
    if (-not $name.Trim()) { return 'A class needs a name.' }
    if ($name -ne $name.Trim()) { return "The name of the class '$name' starts or ends with a space." }
    if ($name -match '[\x00-\x1f]') { return "The name of the class $name holds a control character." }
    if ($New.Type -notin 'User', 'Vendor') { return "A class is a User or a Vendor class, not $($New.Type)." }
    if ($Old -and ($New.Name -ne $Old.Name -or $New.Type -ne $Old.Type)) { return 'The name and the kind of a class do not change: add another class.' }
    try { $null = ConvertTo-OADUCDhcpClassData -Data $New.Data -DataHex $New.DataHex } catch { return $_.Exception.Message }
    if (-not $Old -and @($DhcpServer.ReadClasses() | Where-Object { [string]::Equals($_.Name, $name, [System.StringComparison]::OrdinalIgnoreCase) }).Count) { return "$($DhcpServer.Name) has a class $name already." }
    $null
}

# The standard options a server of this kind knows, as definitions: those of the DHCP console of
# Windows, of Kea, of ISC dhcpd.
function Get-OADUCDhcpStandardOptionDefinition {
    [CmdletBinding()]
    [OutputType([OADUCDhcpOptionDefinition])]
    param([Parameter(Mandatory)] [ValidateSet('Windows', 'Kea', 'Isc')] [string]$Kind)

    foreach ($each in $script:OADUCDhcpOptionDefinition) {
        if ($Kind -eq 'Windows' -and -not $each.Windows) { continue }
        if ($Kind -eq 'Kea' -and -not $each.Kea) { continue }
        if ($Kind -eq 'Isc' -and -not $each.Isc) { continue }
        [OADUCDhcpOptionDefinition]@{
            OptionId = $each.Id
            Name = $each.Name
            Type = $(if ($Kind -eq 'Windows' -and $each.WindowsType) { $each.WindowsType } else { $each.Type })
            Multiple = [bool]$each.Multiple
            Description = "$($each.Description)"
            RecordTypes = [string[]]@($each.RecordTypes)
            KeaName = $each.Kea
            IscName = $each.Isc
            IsStandard = $true
        }
    }
    if ($Kind -eq 'Windows') {
        foreach ($each in $script:OADUCDhcpVendorOptionDefinition) {
            [OADUCDhcpOptionDefinition]@{ OptionId = $each.Id; Name = $each.Name; Type = $each.Type; Description = $each.Description; VendorClass = $each.VendorClass; IsStandard = $true }
        }
    }
}

# The options of the vendor classes of Microsoft a DHCP server of Windows defines.
$script:OADUCDhcpVendorOptionDefinition = @(
    foreach ($class in 'Microsoft Options', 'Microsoft Windows 2000 Options') {
        @{ VendorClass = $class; Id = 1; Name = 'Microsoft Disable Netbios Option'; Type = 'UInt32'; Description = 'Option for enabling or disabling Netbios for Microsoft Windows 2000 Clients' }
        @{ VendorClass = $class; Id = 2; Name = 'Microsoft Release DHCP Lease On Shutdown Option'; Type = 'UInt32'; Description = 'Option for enabling or disabling Windows 2000 Clients to release DHCP lease on shutdown' }
        @{ VendorClass = $class; Id = 3; Name = 'Microsoft Default Router Metric Base'; Type = 'UInt32'; Description = 'Default Router Base Metrics for Microsoft Windows 2000 Clients' }
    }
)

# The classes a DHCP server of Windows has once installed.
$script:OADUCDhcpDefaultClass = @(
    @{ Name = 'Default Routing and Remote Access Class'; Type = 'User'; Data = 'RRAS.Microsoft'; Description = 'User class for remote access clients' }
    @{ Name = 'Default BOOTP Class'; Type = 'User'; Data = 'BOOTP.Microsoft'; Description = 'User class for BOOTP Clients' }
    @{ Name = 'Microsoft Windows 2000 Options'; Type = 'Vendor'; Data = 'MSFT 5.0'; Description = 'Microsoft vendor-specific options for Windows 2000 and above Clients' }
    @{ Name = 'Microsoft Windows 98 Options'; Type = 'Vendor'; Data = 'MSFT 98'; Description = 'Microsoft vendor-specific options for Windows 98 Clients' }
    @{ Name = 'Microsoft Options'; Type = 'Vendor'; Data = 'MSFT'; Description = 'Microsoft vendor-specific options applicable to all Windows Clients' }
)

# The definitions of the options of a server in memory: the standard ones of the kind it stands
# for, then those of the description and of its changes (a standard one changed is kept there).
function Get-OADUCMemoryDhcpOptionDefinition {
    [CmdletBinding()]
    [OutputType([OADUCDhcpOptionDefinition])]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer)

    $kept = @($DhcpServer.MemoryDefinitions)
    $key = { param($Definition) "$($Definition.VendorClass)|$($Definition.OptionId)" }
    $own = @{}
    foreach ($each in $kept) { if ($each) { $own[(& $key $each)] = $each } }
    foreach ($each in @(Get-OADUCDhcpStandardOptionDefinition -Kind (Get-OADUCDhcpServerBehavior -DhcpServer $DhcpServer))) {
        $changed = $own[(& $key $each)]
        if ($changed) { Copy-OADUCDhcpItem -Item $changed; $own.Remove((& $key $each)) } else { $each }
    }
    foreach ($each in $kept) { if ($each -and $own.ContainsKey((& $key $each))) { Copy-OADUCDhcpItem -Item $each } }
}

function Set-OADUCMemoryDhcpOptionDefinition {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer, [AllowNull()] [OADUCDhcpOptionDefinition]$Old, [AllowNull()] [OADUCDhcpOptionDefinition]$New)

    $shown = if ($New) { $New } else { $Old }
    if (-not $PSCmdlet.ShouldProcess("$($shown.OptionId) $($shown.Name)", 'Change the definition of an option')) { return }
    if ($null -eq $DhcpServer.MemoryDefinitions) { $DhcpServer.MemoryDefinitions = [System.Collections.Generic.List[OADUCDhcpOptionDefinition]]::new() }
    foreach ($each in @($DhcpServer.MemoryDefinitions | Where-Object { $_.OptionId -eq $shown.OptionId -and "$($_.VendorClass)" -eq "$($shown.VendorClass)" })) { [void]$DhcpServer.MemoryDefinitions.Remove($each) }
    if ($New) {
        $copy = Copy-OADUCDhcpItem -Item $New
        $copy.IsStandard = [bool]($Old -and $Old.IsStandard)
        $DhcpServer.MemoryDefinitions.Add($copy)
        return
    }
    # Its values go with it, at every level.
    $lists = [System.Collections.Generic.List[object]]::new()
    $lists.Add($DhcpServer.MemoryOptions)
    foreach ($held in @($DhcpServer.MemoryScopes)) {
        $lists.Add($held.Options)
        foreach ($list in @($held.ReservationOptions.Values)) { $lists.Add($list) }
    }
    foreach ($list in $lists) {
        if ($null -eq $list) { continue }
        foreach ($each in @($list | Where-Object { $_.OptionId -eq $Old.OptionId -and "$($_.VendorClass)" -eq "$($Old.VendorClass)" })) { [void]$list.Remove($each) }
    }
}

# The definitions of options of a description: [ { code, name, type, multiple, description,
# vendorClass, recordTypes, defaultValue } ].
function ConvertFrom-OADUCMemoryDhcpOptionDefinition {
    [CmdletBinding()]
    [OutputType([OADUCDhcpOptionDefinition])]
    param([AllowNull()] [object]$Data)

    foreach ($item in @($Data)) {
        if (-not $item) { continue }
        [OADUCDhcpOptionDefinition]@{
            OptionId = [int]$item['code']
            Name = "$($item['name'])"
            Type = $(if ($item['type']) { "$($item['type'])" } else { 'String' })
            Multiple = [bool]$item['multiple']
            Description = "$($item['description'])"
            VendorClass = "$($item['vendorClass'])"
            RecordTypes = [string[]]@($item['recordTypes'] | Where-Object { $_ } | ForEach-Object { "$_" })
            DefaultValue = [string[]]@($item['defaultValue'] | Where-Object { $null -ne $_ } | ForEach-Object { "$_" })
        }
    }
}

# The classes of a server in memory: those a DHCP server of Windows has once installed, then those
# of the description; none for a server that stands for Kea or ISC dhcpd.
function Get-OADUCMemoryDhcpClass {
    [CmdletBinding()]
    [OutputType([OADUCDhcpClass])]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer)

    if ((Get-OADUCDhcpServerBehavior -DhcpServer $DhcpServer) -ne 'Windows') { return }
    foreach ($each in @($DhcpServer.MemoryClasses)) { if ($each) { Copy-OADUCDhcpItem -Item $each } }
}

function Set-OADUCMemoryDhcpClass {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer, [AllowNull()] [OADUCDhcpClass]$Old, [AllowNull()] [OADUCDhcpClass]$New)

    $shown = if ($New) { $New } else { $Old }
    if (-not $PSCmdlet.ShouldProcess($shown.Name, 'Change a class')) { return }
    if ((Get-OADUCDhcpServerBehavior -DhcpServer $DhcpServer) -ne 'Windows') { throw "The user and vendor classes are those of Windows: $($DhcpServer.Name) has none." }
    if ($null -eq $DhcpServer.MemoryClasses) { $DhcpServer.MemoryClasses = [System.Collections.Generic.List[OADUCDhcpClass]]::new() }
    if ($Old) {
        $found = @($DhcpServer.MemoryClasses | Where-Object Name -EQ $Old.Name)
        if (-not $found.Count) { throw "$($DhcpServer.Name) has no class $($Old.Name)." }
        if (-not $New) {
            $used = Get-OADUCDhcpClassPolicy -DhcpServer $DhcpServer -Class $Old
            if ($used) { throw "The class $($Old.Name) is in the conditions of the policy $($used): change the policy first." }
        }
        foreach ($each in $found) { [void]$DhcpServer.MemoryClasses.Remove($each) }
    }
    if ($New) {
        $sent = ConvertTo-OADUCDhcpClassData -Data $New.Data -DataHex $New.DataHex
        $copy = Copy-OADUCDhcpItem -Item $New
        $copy.Data = $sent.Data
        $copy.DataHex = $sent.DataHex
        $DhcpServer.MemoryClasses.Add($copy)
    }
}

# The classes of a description: [ { name, type, description, data | dataHex } ], after those of a
# DHCP server of Windows once installed.
function ConvertFrom-OADUCMemoryDhcpClass {
    [CmdletBinding()]
    [OutputType([OADUCDhcpClass])]
    param([AllowNull()] [object]$Data)

    foreach ($each in $script:OADUCDhcpDefaultClass) {
        $sent = ConvertTo-OADUCDhcpClassData -Data $each.Data
        [OADUCDhcpClass]@{ Name = $each.Name; Type = $each.Type; Description = $each.Description; Data = $sent.Data; DataHex = $sent.DataHex }
    }
    foreach ($item in @($Data)) {
        if (-not $item) { continue }
        $sent = ConvertTo-OADUCDhcpClassData -Data "$($item['data'])" -DataHex "$($item['dataHex'])"
        [OADUCDhcpClass]@{ Name = "$($item['name'])"; Type = $(if ($item['type']) { "$($item['type'])" } else { 'User' }); Description = "$($item['description'])"; Data = $sent.Data; DataHex = $sent.DataHex }
    }
}
