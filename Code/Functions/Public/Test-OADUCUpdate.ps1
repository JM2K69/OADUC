function Test-OADUCUpdate {
    <#
    .SYNOPSIS
        Tells whether a newer version of OADUC, or of its add-ons, is published on the PowerShell
        Gallery.
    .DESCRIPTION
        Compares the version of OADUC loaded in the session with the latest one of the PowerShell
        Gallery (Find-PSResource), as semantic versions: a prerelease comes before its release
        (0.1.4-alpha before 0.1.4), and the prereleases sort by their label (alpha, beta, rc).

        The prereleases of the Gallery count when the version loaded is one, or with -Prerelease; a
        stable version is otherwise only compared with the stable ones. The result gives the command
        that updates the module: Update-PSResource when it was installed from the Gallery,
        Install-PSResource otherwise (a copy of the repository, for instance).

        The add-ons installed that follow the Gallery (their manifest requires a minimum version of
        OADUC, ModuleVersion) are compared too, in AddOns, and the command updates those installed
        from the Gallery with OADUC: Update-PSResource -Name OADUC, OADUC.Contoso. An add-on whose
        package brings OADUC (its manifest requires one version of OADUC only, RequiredVersion) is
        named in Package: OADUC is updated with that package, not from the Gallery, so
        UpdateAvailable is false and no command is given.

        Nothing is installed: the command only reads the Gallery.
    .PARAMETER Prerelease
        Takes the prereleases of the Gallery into account, even when the version loaded is stable.
    .PARAMETER Quiet
        Returns $true when a newer version of OADUC or of an add-on is published, $false otherwise,
        instead of the details.
    .PARAMETER Repository
        Repository of PSResourceGet to look in (Get-PSResourceRepository); PSGallery by default.
    .EXAMPLE
        Test-OADUCUpdate
    .EXAMPLE
        (Test-OADUCUpdate).AddOns
    .EXAMPLE
        if (Test-OADUCUpdate -Quiet) { Update-PSResource -Name OADUC -Prerelease }
    .OUTPUTS
        OADUC.Update
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/test-oaducupdate/
    #>
    [CmdletBinding()]
    [OutputType('OADUC.Update', [bool])]
    param(
        [switch]$Prerelease,
        [switch]$Quiet,
        [string]$Repository = 'PSGallery'
    )

    $installed = Get-OADUCModuleVersion
    $withPrerelease = $Prerelease -or [bool]$installed.Version.PreReleaseLabel
    try {
        $published = @(Find-PSResource -Name 'OADUC' -Repository $Repository -Prerelease:$withPrerelease -ErrorAction Stop)
    } catch {
        throw "The repository $Repository cannot be read, the version of OADUC there is unknown: $($_.Exception.GetBaseException().Message)"
    }
    $latest = $published | ForEach-Object {
        [pscustomobject]@{ Version = ConvertTo-OADUCSemanticVersion -Version $_.Version -Prerelease $_.Prerelease; Resource = $_ }
    } | Sort-Object Version -Descending | Select-Object -First 1
    if (-not $latest) { throw "OADUC is not published in the repository $Repository." }

    # The add-ons that follow the Gallery, each with the latest version of the repository: none
    # when it is not published there.
    $addOns = @(foreach ($module in @(Get-OADUCGalleryAddOn)) {
            $label = "$($module.PrivateData.PSData.Prerelease)"
            $newest = $null
            try {
                $newest = @(Find-PSResource -Name $module.Name -Repository $Repository -Prerelease:$withPrerelease -ErrorAction Stop) |
                    Sort-Object -Property { ConvertTo-OADUCCoreVersion "$($_.Version)" }, { ConvertTo-OADUCSemanticVersion -Version '0.0.0' -Prerelease $_.Prerelease } -Descending |
                    Select-Object -First 1
            } catch {
                Write-Verbose "$($module.Name) is not found in the repository ${Repository}: $($_.Exception.GetBaseException().Message)"
            }
            [pscustomobject]@{
                Name = $module.Name
                InstalledVersion = "$($module.Version)$(if ($label) { "-$label" })"
                LatestVersion = if ($newest) { "$($newest.Version)$(if ($newest.Prerelease) { "-$($newest.Prerelease)" })" }
                UpdateAvailable = [bool]($newest -and (Test-OADUCNewerVersion -Version $newest.Version -Prerelease $newest.Prerelease -Than $module.Version -ThanPrerelease $label))
            }
        })
    $package = @(Get-OADUCPackageAddOn | ForEach-Object Name)

    $available = -not $package.Count -and ($latest.Version -gt $installed.Version -or [bool]@($addOns | Where-Object UpdateAvailable).Count)
    if ($Quiet) { return $available }

    [pscustomobject]@{
        PSTypeName = 'OADUC.Update'
        Name = 'OADUC'
        InstalledVersion = $installed.Version.ToString()
        LatestVersion = $latest.Version.ToString()
        UpdateAvailable = $available
        Published = $latest.Resource.PublishedDate
        Repository = $Repository
        ReleaseNotes = "$($latest.Resource.ReleaseNotes)"
        UpdateCommand = if ($available) { Get-OADUCUpdateCommand -InstalledPath $installed.Path -Latest $latest.Version -Repository $Repository }
        AddOns = $addOns
        Package = $package -join ', '
    }
}
