<#
    Versions of OADUC, as semantic versions (0.1.4-alpha): the one loaded, and those of the PowerShell
    Gallery (Test-OADUCUpdate). A prerelease comes before its release (0.1.4-alpha < 0.1.4), and the
    prereleases sort by their label (alpha < beta < rc).
#>

# A semantic version from the version and the prerelease label of a manifest or of the Gallery.
function ConvertTo-OADUCSemanticVersion {
    [CmdletBinding()]
    [OutputType([semver])]
    param(
        [Parameter(Mandatory)] [version]$Version,
        [AllowNull()] [AllowEmptyString()] [string]$Prerelease
    )

    $label = "$Prerelease".Trim().TrimStart('-')
    [semver]::new($Version.Major, [Math]::Max($Version.Minor, 0), [Math]::Max($Version.Build, 0), $(if ($label) { $label } else { $null }))
}

# The version of the module loaded, and the folder it is loaded from.
function Get-OADUCModuleVersion {
    [CmdletBinding()]
    param()

    # The manifest itself: while the module is imported, its PSModuleInfo has no version yet (0.0).
    $manifest = Import-PowerShellDataFile -LiteralPath (Join-Path $PSScriptRoot 'OADUC.psd1')
    [pscustomobject]@{
        Version = ConvertTo-OADUCSemanticVersion -Version $manifest.ModuleVersion -Prerelease $manifest.PrivateData.PSData.Prerelease
        Path = $PSScriptRoot
    }
}

# The command that installs a newer version: Update-PSResource for a module installed from the
# repository, Install-PSResource otherwise (a copy of the repository, for instance). The add-ons
# that follow the Gallery (Get-OADUCGalleryAddOn) and were installed from the repository are
# updated with OADUC, in the same command: Update-PSResource -Name OADUC, OADUC.Contoso.
function Get-OADUCUpdateCommand {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [string]$InstalledPath,
        [Parameter(Mandatory)] [semver]$Latest,
        [string]$Repository = 'PSGallery'
    )

    $names = @('OADUC')
    $fromRepository = $false
    try {
        $addOns = @(Get-OADUCGalleryAddOn)
        # One name not installed is an error of PSResourceGet: the others are still listed.
        $installed = @(Get-InstalledPSResource -Name (@('OADUC') + @($addOns | ForEach-Object Name)) -ErrorAction SilentlyContinue)
        $within = { param($Resource, [string]$Path) $Resource.InstalledLocation -and $Path.StartsWith($Resource.InstalledLocation, [System.StringComparison]::OrdinalIgnoreCase) }
        $fromRepository = [bool]@($installed | Where-Object { $_.Name -eq 'OADUC' -and (& $within $_ $InstalledPath) })
        foreach ($addOn in $addOns) {
            if (@($installed | Where-Object { $_.Name -eq $addOn.Name -and (& $within $_ $addOn.ModuleBase) }).Count) { $names += $addOn.Name }
        }
    } catch {
        Write-Verbose "The modules installed by PSResourceGet cannot be read: $($_.Exception.Message)"
    }
    '{0}-PSResource -Name {1}{2}{3}' -f $(if ($fromRepository) { 'Update' } else { 'Install' }), ($names -join ', '),
        $(if ($Latest.PreReleaseLabel) { ' -Prerelease' }), $(if ($Repository -ne 'PSGallery') { " -Repository $Repository" })
}

# Whether a version is newer than another: its numbers first (four, the missing ones 0), then its
# prerelease label (a release comes after its prereleases). For the add-ons, whose version can
# have four numbers.
function Test-OADUCNewerVersion {
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)] [version]$Version,
        [AllowNull()] [AllowEmptyString()] [string]$Prerelease,
        [Parameter(Mandatory)] [version]$Than,
        [AllowNull()] [AllowEmptyString()] [string]$ThanPrerelease
    )

    $numbers = ConvertTo-OADUCCoreVersion "$Version"
    $thanNumbers = ConvertTo-OADUCCoreVersion "$Than"
    if ($numbers -ne $thanNumbers) { return $numbers -gt $thanNumbers }
    (ConvertTo-OADUCSemanticVersion -Version '0.0.0' -Prerelease $Prerelease) -gt (ConvertTo-OADUCSemanticVersion -Version '0.0.0' -Prerelease $ThanPrerelease)
}

# Where the import of the module keeps what it last read of the PowerShell Gallery:
# <local data>/OADUC/UpdateCheck.json.
function Get-OADUCUpdateCheckPath {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $data = [Environment]::GetFolderPath([Environment+SpecialFolder]::LocalApplicationData)
    if (-not $data) { $data = Join-Path $HOME '.local' 'share' }
    Join-Path $data 'OADUC' 'UpdateCheck.json'
}

# The versions of OADUC listed on the PowerShell Gallery, read from its feed (a few seconds at
# most: the import does not wait for a slow network).
function Get-OADUCGalleryVersion {
    [CmdletBinding()]
    [OutputType([semver])]
    param([int]$TimeoutSeconds = 8)

    $response = Invoke-WebRequest -Uri "https://www.powershellgallery.com/api/v2/FindPackagesById()?id=%27OADUC%27" -TimeoutSec $TimeoutSeconds -UseBasicParsing -ErrorAction Stop
    $feed = [xml]$response.Content
    $namespaces = @{ m = 'http://schemas.microsoft.com/ado/2007/08/dataservices/metadata' }
    foreach ($node in @(Select-Xml -Xml $feed -XPath '//m:properties' -Namespace $namespaces | ForEach-Object Node)) {
        # An unlisted version is published in 1900.
        $published = [datetime]::MinValue
        if ([datetime]::TryParse("$($node.Published.InnerText)", [cultureinfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$published) -and $published.Year -le 1900) { continue }
        $version = $null
        if ([semver]::TryParse("$($node.Version)", [ref]$version)) { $version }
    }
}

# The latest version of the Gallery for this version of OADUC (the prereleases count for a
# prerelease), read at most once a day: the answer is kept in UpdateCheck.json. $null when the
# Gallery cannot be read; that is kept for an hour, so that a computer without network does not
# wait for the Gallery at each import and each console.
function Get-OADUCLatestGalleryVersion {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [semver]$Installed,
        [TimeSpan]$MaxAge = [TimeSpan]::FromDays(1),
        [TimeSpan]$FailedMaxAge = [TimeSpan]::FromHours(1)
    )

    $path = Get-OADUCUpdateCheckPath
    $cache = $null
    try { $cache = Get-Content -LiteralPath $path -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop } catch { $cache = $null }
    # ConvertFrom-Json gives the date of the check as a DateTime (its time zone kept), else a text.
    $checked = [datetime]::MinValue
    $known = if ($cache.Checked -is [datetime]) { $checked = $cache.Checked; $true }
        else { [datetime]::TryParse("$($cache.Checked)", [cultureinfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::RoundtripKind, [ref]$checked) }
    $fresh = $cache -and $known -and [datetime]::UtcNow - $checked.ToUniversalTime() -lt $(if ($cache.Failed) { $FailedMaxAge } else { $MaxAge })
    if (-not $fresh) {
        $failed = $false
        try {
            $versions = @(Get-OADUCGalleryVersion)
        } catch {
            Write-Verbose "The PowerShell Gallery cannot be read: $($_.Exception.GetBaseException().Message)"
            $failed = $true
            $versions = @()
        }
        $cache = [pscustomobject]@{
            Checked = [datetime]::UtcNow.ToString('o')
            Failed = $failed
            Latest = "$($versions | Sort-Object -Descending | Select-Object -First 1)"
            LatestStable = "$($versions | Where-Object { -not $_.PreReleaseLabel } | Sort-Object -Descending | Select-Object -First 1)"
        }
        try {
            $null = New-Item -ItemType Directory -Path (Split-Path -Path $path -Parent) -Force -ErrorAction Stop
            Set-Content -LiteralPath $path -Value ($cache | ConvertTo-Json) -Encoding utf8 -ErrorAction Stop
        } catch {
            Write-Verbose "What the PowerShell Gallery has is not kept: $($_.Exception.Message)"
        }
    }
    if ($cache.Failed) { return $null }
    $latest = if ($Installed.PreReleaseLabel) { $cache.Latest } else { $cache.LatestStable }
    if ($latest) { [semver]$latest }
}

# The import does not read the Gallery: in a CI, in a non-interactive session, or with
# OADUC_SKIP_UPDATE_CHECK=1.
function Test-OADUCUpdateCheckSkipped {
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    if ($env:OADUC_SKIP_UPDATE_CHECK -eq '1') { return $true }
    foreach ($name in 'CI', 'GITHUB_ACTIONS', 'TF_BUILD') { if ([Environment]::GetEnvironmentVariable($name)) { return $true } }
    if (-not [Environment]::UserInteractive) { return $true }
    [bool](@([Environment]::GetCommandLineArgs()) | Where-Object { $_ -match '^-(?i:noni|noninteractive)$' })
}

# Where OADUC goes on: said at the import, in a session of a user (Write-OADUCImportBanner).
function Get-OADUCMovedNotice {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    'OADUC is now part of HGPM, and is not developed here any more: Install-PSResource -Name HGPM. Its commands and its settings in HGPM: https://jm2k69.github.io/PSGPOTools/en/getting-started/from-oaduc/'
}

# What the import of the module says: its version, the command that installs a newer one, and that
# OADUC goes on in HGPM. Never fails the import.
function Write-OADUCImportBanner {
    [CmdletBinding()]
    param()

    try {
        $installed = Get-OADUCModuleVersion
        $message = "OADUC $($installed.Version)"
        $addOns = @(Find-OADUCAddOn)
        foreach ($addOn in $addOns) { $message += " + $($addOn.Name -replace '^OADUC\.', '') $($addOn.Version)" }
        # An add-on whose package brings this OADUC: OADUC is updated with the package, not from the
        # Gallery. The add-ons that follow the Gallery are in its command.
        if (-not @(Get-OADUCPackageAddOn).Count -and -not (Test-OADUCUpdateCheckSkipped)) {
            $latest = Get-OADUCLatestGalleryVersion -Installed $installed.Version
            if ($latest -and $latest -gt $installed.Version) {
                $message += "`nOADUC $latest is available on the PowerShell Gallery: $(Get-OADUCUpdateCommand -InstalledPath $installed.Path -Latest $latest), then open a new PowerShell session. (Test-OADUCUpdate for the details; OADUC_SKIP_UPDATE_CHECK=1 skips this check.)"
            }
        }
        if (-not (Test-OADUCUpdateCheckSkipped)) { $message += "`n$(Get-OADUCMovedNotice)" }
        Write-Information -MessageData $message -InformationAction Continue
    } catch {
        Write-Verbose "The version of OADUC is not shown: $($_.Exception.Message)"
    }
}
