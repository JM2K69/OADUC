# A name matches a name given to a command: the same name (case-insensitive), or the wildcard
# pattern when it has * or ?. Brackets are part of the name ('Servers [Lyon]'), not a range of
# characters: as a -like pattern, such a name would match nothing, or throw.
function Test-OADUCNameMatch {
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [AllowNull()] [AllowEmptyString()] [string]$Name,
        [Parameter(Mandatory)] [string]$Pattern
    )

    if ($Pattern.IndexOfAny([char[]]'*?') -lt 0) { return [string]::Equals($Name, $Pattern, [System.StringComparison]::OrdinalIgnoreCase) }
    $escaped = $Pattern.Replace('`', '``').Replace('[', '`[').Replace(']', '`]')
    [System.Management.Automation.WildcardPattern]::new($escaped, [System.Management.Automation.WildcardOptions]::IgnoreCase).IsMatch("$Name")
}
