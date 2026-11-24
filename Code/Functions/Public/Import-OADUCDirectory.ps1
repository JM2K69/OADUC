function Import-OADUCDirectory {
    <#
    .SYNOPSIS
        Reads a domain, its organizational units and containers from a JSON description.
    .DESCRIPTION
        The directory is described in a JSON file instead of being read from Active Directory: for
        the tests, a demonstration of the consoles, a domain not reachable. Its changes stay in
        memory.

        JSON format:
            domain               DNS name of the domain (required)
            netBiosName          NetBIOS name of the domain (CORP)
            description          description of the domain
            containers           containers below the domain: [ { name (required), kind
                                 (Container, the default, or Builtin), description, advanced } ]
            organizationalUnits  [ { name (required), description, organizationalUnits } ]

        A sample is shipped with the module: Samples/Directory.sample.json.
    .PARAMETER Path
        Path of the JSON file.
    .EXAMPLE
        Import-OADUCDirectory -Path (Join-Path (Split-Path (Get-Module OADUC).Path) 'Samples' 'Directory.sample.json')
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/import-oaducdirectory/
    #>
    [CmdletBinding()]
    [OutputType([OADUCDirectory])]
    Param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $data = Get-Content -LiteralPath $Path -Raw -ErrorAction Stop | ConvertFrom-Json -AsHashtable -ErrorAction Stop
    if (-not $data.domain) { throw "'$Path': the 'domain' property is required." }
    $directory = [OADUCDirectory]::new($data.domain)
    $directory.Source = "JSON file $((Resolve-Path -LiteralPath $Path).Path), changes in memory"
    $directory.NetBiosName = "$($data.netBiosName)"
    $directory.Domain.Description = "$($data.description)"

    foreach ($entry in @($data.containers)) {
        if (-not $entry) { continue }
        if (-not $entry.name) { throw "'$Path': a container has no name." }
        $kind = if ($entry.kind) { [OADUCContainerKind]$entry.kind } else { [OADUCContainerKind]::Container }
        if ($kind -notin [OADUCContainerKind]::Container, [OADUCContainerKind]::Builtin) { throw "'$Path': the container '$($entry.name)' is of kind ${kind}: Container or Builtin." }
        $container = $directory.AddContainer($directory.Domain, $entry.name, ('CN={0},{1}' -f [OADUCDirectory]::EscapeRdnValue($entry.name), $directory.Domain.DistinguishedName), $kind)
        $container.Description = "$($entry.description)"
        $container.IsAdvanced = [bool]$entry.advanced
    }
    # The OUs and the OUs below them.
    $add = {
        param($Parent, $Entries)
        foreach ($entry in @($Entries)) {
            if (-not $entry) { continue }
            if (-not $entry.name) { throw "'$Path': an organizational unit below $($Parent.DistinguishedName) has no name." }
            $unit = $directory.AddOrganizationalUnit($Parent, $entry.name)
            $unit.Description = "$($entry.description)"
            & $add $unit $entry.organizationalUnits
        }
    }
    & $add $directory.Domain $data.organizationalUnits
    $directory.SortContainers()
    $directory
}
