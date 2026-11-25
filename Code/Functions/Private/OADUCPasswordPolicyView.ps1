<#
    What Show-OADUCPasswordSettings shows of the fine-grained password policies, in the language of
    the interface: the settings of a PSO, its line in the list, the users and groups, and the rows of
    the Resultant Password Settings view. Kept free of any Avalonia type (the rows are the classes of
    AvaloniaModels.ps1) so that it can be tested without a UI. From the PSO Manager of HGPM.
#>

# A number of days or minutes of a duration ("1.5", "42").
function Format-OADUCPasswordPolicyNumber {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [double]$Value)

    [Math]::Round($Value, 2).ToString('0.##', [cultureinfo]::InvariantCulture)
}

# A number of days or of minutes, singular or plural.
function Format-OADUCPasswordPolicyDuration {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [TimeSpan]$Value, [switch]$Minutes)

    $number = if ($Minutes) { $Value.TotalMinutes } else { $Value.TotalDays }
    $text = Format-OADUCPasswordPolicyNumber $number
    if ($Minutes) { if ($text -eq '1') { Get-OADUCText '{0} minute' $text } else { Get-OADUCText '{0} minutes' $text } }
    elseif ($text -eq '1') { Get-OADUCText '{0} day' $text } else { Get-OADUCText '{0} days' $text }
}

# The settings of a PSO, or of the password policy of the domain: Key and Value rows.
function Get-OADUCPasswordPolicySettingRow {
    [CmdletBinding()]
    [OutputType([AvaloniaSettingRow])]
    param([Parameter(Mandatory)] [OADUCPasswordPolicy]$Policy)

    $row = { param($Key, $Value) $item = [AvaloniaSettingRow]::new(); $item.Key = $Key; $item.Value = $Value; $item }
    $yesNo = { param($Value) if ($Value) { Get-OADUCText 'Yes' } else { Get-OADUCText 'No' } }
    if (-not $Policy.IsDefault) { & $row (Get-OADUCText 'Precedence') "$($Policy.Precedence)" }
    & $row (Get-OADUCText 'Minimum password length') $(if ($Policy.MinPasswordLength) { Get-OADUCText '{0} characters' $Policy.MinPasswordLength } else { Get-OADUCText 'Not enforced' })
    & $row (Get-OADUCText 'Password history') $(if ($Policy.PasswordHistoryCount) { Get-OADUCText '{0} passwords remembered' $Policy.PasswordHistoryCount } else { Get-OADUCText 'Not enforced' })
    & $row (Get-OADUCText 'Password must meet complexity requirements') (& $yesNo $Policy.ComplexityEnabled)
    & $row (Get-OADUCText 'Store password using reversible encryption') (& $yesNo $Policy.ReversibleEncryptionEnabled)
    & $row (Get-OADUCText 'Minimum password age') $(if ($Policy.MinPasswordAge -gt [TimeSpan]::Zero) { Format-OADUCPasswordPolicyDuration $Policy.MinPasswordAge } else { Get-OADUCText 'Not enforced' })
    & $row (Get-OADUCText 'Maximum password age') $(if ($Policy.MaxPasswordAge -gt [TimeSpan]::Zero) { Format-OADUCPasswordPolicyDuration $Policy.MaxPasswordAge } else { Get-OADUCText 'The password never expires' })
    if ($Policy.LockoutThreshold) {
        & $row (Get-OADUCText 'Account lockout') (Get-OADUCText 'After {0} failed logon attempts' $Policy.LockoutThreshold)
        & $row (Get-OADUCText 'Reset failed logon attempts count after') (Format-OADUCPasswordPolicyDuration $Policy.LockoutObservationWindow -Minutes)
        & $row (Get-OADUCText 'Account will be locked out') $(if ($Policy.LockoutDuration -gt [TimeSpan]::Zero) { Get-OADUCText 'For {0}' (Format-OADUCPasswordPolicyDuration $Policy.LockoutDuration -Minutes) } else { Get-OADUCText 'Until an administrator manually unlocks the account' })
    } else {
        & $row (Get-OADUCText 'Account lockout') (Get-OADUCText 'Not enforced')
    }
    if (-not $Policy.IsDefault) {
        & $row (Get-OADUCText 'Protect from accidental deletion') (& $yesNo $Policy.ProtectedFromAccidentalDeletion)
        if ($Policy.Modified) { & $row (Get-OADUCText 'Modified') ([datetime]$Policy.Modified).ToLocalTime().ToString('g', [cultureinfo]::CurrentCulture) }
    }
}

# The settings of a PSO in one line: length, history, maximum age, lockout.
function Get-OADUCPasswordPolicySummary {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCPasswordPolicy]$Policy)

    @(
        if ($Policy.MinPasswordLength) { Get-OADUCText '{0} characters' $Policy.MinPasswordLength } else { Get-OADUCText 'no minimum length' }
        Get-OADUCText 'history {0}' $Policy.PasswordHistoryCount
        if ($Policy.MaxPasswordAge -gt [TimeSpan]::Zero) { Get-OADUCText 'expires after {0} days' (Format-OADUCPasswordPolicyNumber $Policy.MaxPasswordAge.TotalDays) } else { Get-OADUCText 'never expires' }
        if ($Policy.LockoutThreshold) { Get-OADUCText 'locked out after {0} attempts' $Policy.LockoutThreshold } else { Get-OADUCText 'no lockout' }
    ) -join ', '
}

# A PSO in the list of the Password Settings view.
function ConvertTo-OADUCPasswordPolicyRow {
    [CmdletBinding()]
    [OutputType([AvaloniaPasswordPolicyRow])]
    param([Parameter(Mandatory)] [OADUCPasswordPolicy]$Policy)

    $row = [AvaloniaPasswordPolicyRow]::new()
    $row.Precedence = "$($Policy.Precedence)"
    $row.Name = $Policy.Name
    $row.Description = $Policy.Description
    $row.Summary = Get-OADUCPasswordPolicySummary -Policy $Policy
    $row.AppliesTo = "$($Policy.AppliesTo.Count)"
    $row.IsProtected = $Policy.ProtectedFromAccidentalDeletion
    $row.Policy = $Policy
    $row
}

# What an account is: a user, or the scope and kind of a group.
function Get-OADUCPasswordAccountKindText {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCPasswordAccount]$Account)

    if ($Account.Kind -ne 'Group') { return Get-OADUCText 'User' }
    if ($Account.IsBuiltin) { return Get-OADUCText 'Built-in local group' }
    if ($Account.IsSecurityGroup) {
        Get-OADUCText $(switch ($Account.GroupScope) { 'Global' { 'Global security group' } 'Universal' { 'Universal security group' } default { 'Domain local security group' } })
    } else {
        Get-OADUCText $(switch ($Account.GroupScope) { 'Global' { 'Global distribution group' } 'Universal' { 'Universal distribution group' } default { 'Domain local distribution group' } })
    }
}

# A user or a group in a list; a subject the domain does not have anymore keeps its name only.
function ConvertTo-OADUCPasswordAccountRow {
    [CmdletBinding()]
    [OutputType([AvaloniaPasswordAccountRow])]
    param(
        [OADUCPasswordAccount]$Account,
        # A subject of a PSO not found in the domain
        [string]$DistinguishedName
    )

    $row = [AvaloniaPasswordAccountRow]::new()
    if ($Account) {
        $row.Name = $Account.Name
        $row.Kind = Get-OADUCPasswordAccountKindText -Account $Account
        $row.IconData = Get-OADUCIconData -Name $(if ($Account.Kind -eq 'Group') { 'people' } else { 'person' })
        $row.DistinguishedName = $Account.DistinguishedName
        $row.Account = $Account
    } else {
        $row.Name = (($DistinguishedName -split '(?<!\\),')[0] -replace '^(?i)CN=', '') -replace '\\(.)', '$1'
        $row.Kind = Get-OADUCText 'Not found in the domain'
        $row.IconData = Get-OADUCIconData -Name 'info'
        $row.DistinguishedName = $DistinguishedName
    }
    $row
}

# The users and groups a PSO applies to, as rows: each one read from the domain, else by its name.
function Get-OADUCPasswordSubjectRow {
    [CmdletBinding()]
    [OutputType([AvaloniaPasswordAccountRow])]
    param(
        [Parameter(Mandatory)] [OADUCPasswordPolicyStore]$Store,
        [Parameter(Mandatory)] [AllowEmptyCollection()] [string[]]$DistinguishedName
    )

    foreach ($dn in $DistinguishedName) {
        $account = $null
        try { $account = $Store.GetAccount($dn) } catch { Write-Verbose "The subject $dn cannot be read: $($_.Exception.Message)" }
        if ($account) { ConvertTo-OADUCPasswordAccountRow -Account $account } else { ConvertTo-OADUCPasswordAccountRow -DistinguishedName $dn }
    }
}

# A PSO that concerns an account (Resolve-OADUCPasswordPolicy), in the Resultant Password Settings
# view: how it reaches the account, whether it applies, and why.
function ConvertTo-OADUCPasswordCandidateRow {
    [CmdletBinding()]
    [OutputType([AvaloniaPasswordCandidateRow])]
    param(
        [Parameter(Mandatory)] $Candidate,
        [Parameter(Mandatory)] $Result,
        [Parameter(Mandatory)] [OADUCPasswordPolicyStore]$Store
    )

    $isDomain = $Candidate.Policy.IsDefault
    $row = [AvaloniaPasswordCandidateRow]::new()
    $row.Order = "$($Candidate.Order)"
    $row.Name = if ($isDomain) { Get-OADUCText 'Default domain password policy' } else { $Candidate.Name }
    $row.Precedence = if ($isDomain) { '' } else { Get-OADUCText 'Precedence {0}' $Candidate.Precedence }
    $row.Through = if ($isDomain) { Get-OADUCText 'Password policy of the domain' } else {
        @(foreach ($way in $Candidate.AppliesThrough) { if ($way -eq 'Direct') { Get-OADUCText 'Directly applied' } else { Get-OADUCText 'Through {0}' $way } }) -join '; '
    }
    $row.IsApplied = $Candidate.Status -eq 'Applied'
    $row.Status = Get-OADUCText $(switch ($Candidate.Status) { 'Applied' { 'Applies' } 'GroupIgnored' { 'Ignored' } default { 'Not applied' } })
    $row.StatusBrush = switch ($Candidate.Status) { 'Applied' { '#107C10' } 'GroupIgnored' { '#CA5010' } default { '#8A8886' } }
    $row.Reason = switch ($Candidate.Status) {
        'Applied' {
            if ($isDomain) { Get-OADUCText 'Applies: no password settings object applies to the account.' }
            elseif ($Result.Kind -eq 'Group') { Get-OADUCText 'Applies to the members of the group that no closer password settings object concerns.' }
            else { Get-OADUCText 'Applies.' }
        }
        'DirectWins' { Get-OADUCText 'Not applied: a password settings object applies directly to the account, which wins over those of its groups.' }
        'GroupIgnored' {
            $groups = @($Candidate.IgnoredGroups) -join ', '
            if ($Store.GroupRule -eq 'Security') { Get-OADUCText 'Not applied: {0} passes no password settings on. With Samba AD, only the security groups that are not built-in do.' $groups }
            else { Get-OADUCText 'Not applied: {0} passes no password settings on. Only global security groups do.' $groups }
        }
        default {
            if ($isDomain) { Get-OADUCText 'Not applied: {0} applies.' $Result.AppliedPolicy }
            else { Get-OADUCText 'Not applied: {0} comes first (a lower precedence, or the same one and a smaller GUID).' $Result.AppliedPolicy }
        }
    }
    $row
}
