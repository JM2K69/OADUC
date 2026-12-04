<#
    The policies of the DHCP servers: their conditions (what a client sends, compared with values),
    the addresses of their ranges and their options; the checks made before one is written,
    whatever the server; those of a server in memory.
#>

# The kinds of conditions, and what their values are: a class by its name (Windows) or what the
# client sends (Kea), hexadecimal bytes, a name.
$script:OADUCDhcpPolicyConditionType = [ordered]@{
    VendorClass = 'Text'
    UserClass = 'Text'
    MacAddress = 'Hex'
    ClientId = 'Hex'
    Fqdn = 'Name'
    RelayAgent = 'Hex'
    CircuitId = 'Hex'
    RemoteId = 'Hex'
    SubscriberId = 'Hex'
}

# A value of a condition written as OADUC keeps it: hexadecimal bytes in lower case joined by
# dashes (00-15-5d), a name in lower case; a trailing * (what starts so), for a name a leading *
# (what ends so). Throws what is wrong.
function ConvertTo-OADUCDhcpPolicyValue {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [string]$Type, [AllowEmptyString()] [string]$Value)

    $kind = $script:OADUCDhcpPolicyConditionType[$Type]
    if (-not $kind) { throw "A condition is on $(@($script:OADUCDhcpPolicyConditionType.Keys) -join ', '), not $Type." }
    $text = "$Value".Trim()
    if (-not $text) { throw "A condition $Type needs a value." }
    $starts = $text.EndsWith('*')
    $ends = $text.StartsWith('*') -and $text.Length -gt 1
    switch ($kind) {
        'Hex' {
            if ($ends) { throw "$text ($Type): a value in hexadecimal may end with *, not start with it." }
            $bytes = $text.TrimEnd('*') -replace '^0x', '' -replace '[\s:.-]', ''
            if (-not $bytes -or $bytes -notmatch '^[0-9a-fA-F]+$' -or $bytes.Length % 2) { throw "$text ($Type) is not bytes in hexadecimal (00-15-5d, 00155d, 00-15-5d*)." }
            if ($Type -eq 'MacAddress' -and -not $starts -and $bytes.Length -ne 12) { throw "$text is not a MAC address: 6 bytes, or its first bytes followed by * (00-15-5d*)." }
            $joined = (($bytes.ToLowerInvariant() -split '(..)' | Where-Object { $_ }) -join '-')
            return $(if ($starts) { "$joined*" } else { $joined })
        }
        'Name' {
            if ($starts -and $ends) { throw "$text (Fqdn): a name starts with * or ends with *, not both." }
            $name = $text.Trim('*').ToLowerInvariant()
            if (-not $name -or $name -notmatch '^[a-z0-9_.-]+$') { throw "$text is not a DNS name (Fqdn)." }
            return $(if ($starts) { "$name*" } elseif ($ends) { "*$name" } else { $name })
        }
        default {
            if ($ends) { throw "$text ($Type): a class may end with *, not start with it." }
            return $text
        }
    }
}

# What is wrong in a policy before it is written; $null when nothing is. A policy of a scope gives
# addresses of the range of its scope; its ranges overlap neither each other nor those of the other
# policies of the scope.
function Test-OADUCDhcpPolicy {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer, [AllowNull()] [OADUCDhcpScope]$Scope, [AllowNull()] [OADUCDhcpPolicy]$Old, [Parameter(Mandatory)] [OADUCDhcpPolicy]$New)

    # A class of the configuration of the server OADUC did not write (Kea): its test as it is.
    if ($Old -and -not @($Old.Conditions).Count -and $Old.Expression) { return "The policy $($Old.Name) was not written by OADUC: its test ($($Old.Expression)) is changed in the configuration of the server." }
    $name = "$($New.Name)"
    if (-not $name.Trim()) { return 'A policy needs a name.' }
    if ($name -ne $name.Trim()) { return "The name of the policy '$name' starts or ends with a space." }
    if ($name.Length -gt 64) { return "The name of the policy $name is longer than 64 characters." }
    if ($name -match '[\x00-\x1f]') { return "The name of the policy $name holds a control character." }
    $others = @($DhcpServer.ReadPolicies($Scope) | Where-Object { -not $Old -or $_.Name -ne $Old.Name })
    $where = if ($Scope) { "the scope $($Scope.ScopeId)" } else { "the server $($DhcpServer.Name)" }
    if (@($others | Where-Object Name -EQ $name).Count) { return "$where has a policy $name already." }
    if ($New.Condition -notin 'AND', 'OR') { return "The conditions of a policy combine with AND or OR, not $($New.Condition)." }
    if (-not @($New.Conditions).Count) { return "The policy $name needs a condition." }
    $behavior = Get-OADUCDhcpServerBehavior -DhcpServer $DhcpServer
    $classes = if ($behavior -eq 'Windows') { @($DhcpServer.ReadClasses()) } else { @() }
    foreach ($condition in @($New.Conditions)) {
        if (-not $script:OADUCDhcpPolicyConditionType.Contains("$($condition.Type)")) { return "A condition is on $(@($script:OADUCDhcpPolicyConditionType.Keys) -join ', '), not $($condition.Type)." }
        if ($condition.Operator -notin 'EQ', 'NE') { return "A condition of the policy $name compares with EQ or NE, not $($condition.Operator)." }
        if (-not @($condition.Value).Count) { return "The condition $($condition.Type) of the policy $name needs a value." }
        foreach ($value in @($condition.Value)) {
            try { $null = ConvertTo-OADUCDhcpPolicyValue -Type $condition.Type -Value $value } catch { return $_.Exception.Message }
            # Windows names its classes: the condition names one of them.
            if ($behavior -eq 'Windows' -and $condition.Type -in 'VendorClass', 'UserClass') {
                $type = $condition.Type -replace 'Class$', ''
                $className = "$value".TrimEnd('*')
                if (-not @($classes | Where-Object { $_.Type -eq $type -and $_.Name -eq $className }).Count) { return "$($DhcpServer.Name) has no $($type.ToLowerInvariant()) class $className." }
            }
        }
    }
    if ($null -ne $New.LeaseDuration -and $New.LeaseDuration -lt [timespan]::Zero) { return "The lease duration of the policy $name is negative." }
    $ranges = @($New.Ranges | Where-Object { $_ })
    if ($ranges.Count -and -not $Scope) { return "The policy $name of the server gives no addresses: the ranges are those of a policy of a scope." }
    $first = if ($Scope) { [OADUCDhcpServer]::AddressNumber($Scope.StartRange) }
    $last = if ($Scope) { [OADUCDhcpServer]::AddressNumber($Scope.EndRange) }
    $taken = [System.Collections.Generic.List[object]]::new()
    foreach ($other in $others) { foreach ($each in @($other.Ranges)) { if ($each) { $taken.Add(@([OADUCDhcpServer]::AddressNumber($each.StartAddress), [OADUCDhcpServer]::AddressNumber($each.EndAddress), $other.Name)) } } }
    foreach ($range in $ranges) {
        $start = ConvertTo-OADUCDhcpAddressNumber -Address $range.StartAddress
        $end = ConvertTo-OADUCDhcpAddressNumber -Address $range.EndAddress
        if ($null -eq $start -or $null -eq $end) { return "$range is not a range of IPv4 addresses." }
        if ($start -gt $end) { return "The range $range ends before it starts." }
        if ($start -lt $first -or $end -gt $last) { return "The range $range is out of the range of the scope $($Scope.ScopeId) ($($Scope.StartRange) - $($Scope.EndRange))." }
        foreach ($each in $taken) {
            if ($start -le $each[1] -and $end -ge $each[0]) { return "The range $range overlaps a range of the policy $($each[2])." }
        }
        $taken.Add(@($start, $end, $name))
    }
    $null
}

# A policy copied with its conditions and ranges: what a server in memory gives is its copy.
function Copy-OADUCDhcpPolicy {
    [CmdletBinding()]
    [OutputType([OADUCDhcpPolicy])]
    param([Parameter(Mandatory)] [OADUCDhcpPolicy]$Policy)

    $copy = Copy-OADUCDhcpItem -Item $Policy
    $copy.Conditions = [OADUCDhcpPolicyCondition[]]@(foreach ($each in @($Policy.Conditions)) {
            if ($each) { [OADUCDhcpPolicyCondition]@{ Type = $each.Type; Operator = $each.Operator; Value = [string[]]@($each.Value) } }
        })
    $copy
}

# The conditions of a policy with their values as OADUC keeps them.
function ConvertTo-OADUCDhcpPolicyCondition {
    [CmdletBinding()]
    [OutputType([OADUCDhcpPolicyCondition[]])]
    param([AllowEmptyCollection()] [OADUCDhcpPolicyCondition[]]$Condition)

    , [OADUCDhcpPolicyCondition[]]@(foreach ($each in @($Condition)) {
            if (-not $each) { continue }
            [OADUCDhcpPolicyCondition]@{
                Type = $each.Type
                Operator = "$($each.Operator)".ToUpperInvariant()
                Value = [string[]]@($each.Value | ForEach-Object { ConvertTo-OADUCDhcpPolicyValue -Type $each.Type -Value $_ })
            }
        })
}

# The policies of a description: [ { name, description, enabled, processingOrder, condition,
# conditions: [ { type, operator, values } ], ranges: [ [ start, end ] ], leaseDuration } ].
function ConvertFrom-OADUCMemoryDhcpPolicy {
    [CmdletBinding()]
    [OutputType([OADUCDhcpPolicy])]
    param([AllowNull()] [object]$Data, [string]$ScopeId)

    $order = 0
    foreach ($item in @($Data)) {
        if (-not $item) { continue }
        $order++
        $policy = [OADUCDhcpPolicy]::new()
        $policy.Name = "$($item['name'])"
        $policy.ScopeId = $ScopeId
        $policy.Description = "$($item['description'])"
        $policy.Enabled = if ($null -ne $item['enabled']) { [bool]$item['enabled'] } else { $true }
        $policy.ProcessingOrder = if ($item['processingOrder']) { [int]$item['processingOrder'] } else { $order }
        $policy.Condition = if ($item['condition']) { "$($item['condition'])".ToUpperInvariant() } else { 'AND' }
        $policy.Conditions = ConvertTo-OADUCDhcpPolicyCondition -Condition @(foreach ($each in @($item['conditions'])) {
                if ($each) { [OADUCDhcpPolicyCondition]@{ Type = "$($each['type'])"; Operator = $(if ($each['operator']) { "$($each['operator'])" } else { 'EQ' }); Value = [string[]]@($each['values'] | ForEach-Object { "$_" }) } }
            })
        $policy.Ranges = [OADUCDhcpRange[]]@(foreach ($each in @($item['ranges'])) { if ($each) { [OADUCDhcpRange]::new("$($each[0])", "$($each[1])") } })
        if ($item['leaseDuration']) { $policy.LeaseDuration = [timespan]::Parse("$($item['leaseDuration'])", [cultureinfo]::InvariantCulture) }
        $policy
    }
}

function Get-OADUCMemoryDhcpPolicy {
    [CmdletBinding()]
    [OutputType([OADUCDhcpPolicy])]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer, [AllowNull()] [OADUCDhcpScope]$Scope)

    $scopeId = if ($Scope) { $Scope.ScopeId } else { '' }
    foreach ($each in @($DhcpServer.MemoryPolicies)) {
        if ($each -and "$($each.ScopeId)" -eq $scopeId) { Copy-OADUCDhcpPolicy -Policy $each }
    }
}

# A policy created, changed or deleted in memory: the ranks of the policies of its level kept from
# 1 on, as Windows keeps them; its options renamed or deleted with it.
function Set-OADUCMemoryDhcpPolicy {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer, [AllowNull()] [OADUCDhcpScope]$Scope, [AllowNull()] [OADUCDhcpPolicy]$Old, [AllowNull()] [OADUCDhcpPolicy]$New)

    $shown = if ($New) { $New } else { $Old }
    if (-not $PSCmdlet.ShouldProcess($shown.Name, 'Change a policy')) { return }
    if ($null -eq $DhcpServer.MemoryPolicies) { $DhcpServer.MemoryPolicies = [System.Collections.Generic.List[OADUCDhcpPolicy]]::new() }
    $scopeId = if ($Scope) { $Scope.ScopeId } else { '' }
    $level = [System.Collections.Generic.List[OADUCDhcpPolicy]]::new()
    foreach ($each in @($DhcpServer.MemoryPolicies | Sort-Object ProcessingOrder)) { if ($each -and "$($each.ScopeId)" -eq $scopeId) { $level.Add($each) } }
    $index = -1
    if ($Old) {
        for ($i = 0; $i -lt $level.Count; $i++) { if ($level[$i].Name -eq $Old.Name) { $index = $i } }
        if ($index -lt 0) { throw "$(if ($Scope) { "The scope $scopeId" } else { "The server $($DhcpServer.Name)" }) has no policy $($Old.Name)." }
        [void]$DhcpServer.MemoryPolicies.Remove($level[$index])
        $level.RemoveAt($index)
    }
    # Its options: those of the server for a policy of the server, those of the scope otherwise.
    if ($Scope) { $options = (Get-OADUCMemoryDhcpScopeEntry -DhcpServer $DhcpServer -ScopeId $scopeId).Options } else { $options = $DhcpServer.MemoryOptions }
    if ($Old) {
        foreach ($each in @($options | Where-Object PolicyName -EQ $Old.Name)) {
            if ($New) { $each.PolicyName = $New.Name } else { [void]$options.Remove($each) }
        }
    }
    if ($New) {
        $copy = Copy-OADUCDhcpPolicy -Policy $New
        $copy.ScopeId = $scopeId
        $copy.Conditions = ConvertTo-OADUCDhcpPolicyCondition -Condition $copy.Conditions
        $at = if ($New.ProcessingOrder -ge 1) { [Math]::Min($New.ProcessingOrder, $level.Count + 1) - 1 } elseif ($index -ge 0) { $index } else { $level.Count }
        $level.Insert($at, $copy)
        $DhcpServer.MemoryPolicies.Add($copy)
    }
    for ($i = 0; $i -lt $level.Count; $i++) { $level[$i].ProcessingOrder = $i + 1 }
}

# The conditions given to New-OADUCDhcpPolicy and Set-OADUCDhcpPolicy as the cmdlets of Windows
# take them: -MacAddress EQ, 00-15-5d* (EQ when no operator is given). A kind given without values
# (Set-OADUCDhcpPolicy -Fqdn @()) is a condition without values: it is taken out.
function ConvertTo-OADUCDhcpPolicyConditionList {
    [CmdletBinding()]
    [OutputType([OADUCDhcpPolicyCondition])]
    param([Parameter(Mandatory)] [System.Collections.IDictionary]$Bound)

    foreach ($type in $script:OADUCDhcpPolicyConditionType.Keys) {
        if (@($Bound.Keys) -notcontains $type) { continue }
        $values = @($Bound[$type] | ForEach-Object { "$_" } | Where-Object { $_.Trim() })
        $operator = 'EQ'
        if ($values.Count -and $values[0].Trim() -in 'EQ', 'NE') {
            $operator = $values[0].Trim().ToUpperInvariant()
            $values = @($values | Select-Object -Skip 1)
        }
        [OADUCDhcpPolicyCondition]@{ Type = $type; Operator = $operator; Value = [string[]]$values }
    }
}
