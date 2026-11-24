<#
    Items of the status bar of the consoles: this computer (name and system), its addresses, its
    domain, the domain controller the directory was read from and the account, and the version of
    OADUC. Kept free of any Avalonia type so it can be tested without a UI.
#>

function Get-OADUCStatusBarItem {
    [CmdletBinding()]
    [OutputType([AvaloniaStatusItem])]
    param(
        [Parameter(Mandatory)]
        [OADUCPlatform]$Platform,

        [OADUCDirectory]$Directory,

        [string]$DirectoryError
    )

    function New-StatusItem {
        param([string]$Icon, [string]$Text, [string]$ToolTip)
        $item = [AvaloniaStatusItem]::new()
        $item.IconData = Get-OADUCIconData -Name $Icon
        $item.Text = $Text
        $item.ToolTip = if ($ToolTip) { $ToolTip } else { $Text }
        $item
    }

    # This computer: its name, its system, and its role when it is a domain controller.
    $system = if ($Platform.OperatingSystemDescription) { $Platform.OperatingSystemDescription } else { $Platform.OperatingSystem }
    $hostText = "$($Platform.ComputerName) - $system"
    if ($Platform.IsDomainController) { $hostText += Get-OADUCText ' ({0} domain controller)' $Platform.DomainControllerType }
    New-StatusItem 'desktop' $hostText (Get-OADUCText 'This computer: {0}' "$Platform")

    $addresses = @($Platform.IPAddresses | Where-Object { $_ })
    if ($addresses.Count) {
        New-StatusItem 'location' "IP $($addresses -join ', ')" (Get-OADUCText 'Addresses of this computer: {0}' ($addresses -join ', '))
    } else {
        New-StatusItem 'location' (Get-OADUCText 'No network address') (Get-OADUCText 'No network interface of this computer is up.')
    }

    $domain = if ($Platform.DomainName) { Get-OADUCText 'Domain {0}' $Platform.DomainName } else { Get-OADUCText 'Not in a domain' }
    New-StatusItem 'globe' $domain

    # The domain controller the directory comes from, and the account it was read with.
    if ($Directory -is [OADUCLdapDirectory]) {
        New-StatusItem 'server' "DC $($Directory.Server) ($($Directory.ServerType))" (Get-OADUCText 'Directory {0}' $Directory.Source)
        if ($Directory.Account) {
            New-StatusItem 'person' (Get-OADUCText $(if ($Directory.IsReadOnly) { 'Connected as {0} (read only)' } else { 'Connected as {0}' }) $Directory.Account) $(
                if ($Directory.IsReadOnly) { Get-OADUCText 'The directory is read as {0}: nothing can be changed.' $Directory.Account }
                elseif ($Directory.IsDomainAdministrator) { Get-OADUCText 'The directory is read as {0}, an administrator of the domain.' $Directory.Account }
                else { Get-OADUCText 'The directory is read as {0}: it changes what its rights in the domain allow.' $Directory.Account })
        }
    } elseif ($Directory.IsDemonstration) {
        New-StatusItem 'server' (Get-OADUCText 'No domain controller: demonstration directory') (Get-OADUCText 'No Active Directory or Samba AD domain was discovered: the directory shown is sample data.')
    } elseif ($Directory) {
        New-StatusItem 'server' (Get-OADUCText 'No domain controller: {0} offline' $Directory.DomainName) (Get-OADUCText 'Directory {0}' $Directory.Source)
    } elseif ($DirectoryError) {
        New-StatusItem 'server' (Get-OADUCText 'Domain controller not reached') $DirectoryError
    } else {
        New-StatusItem 'server' (Get-OADUCText 'No directory read')
    }
}

# The version of OADUC in the status bar of the consoles, with a dot: green when it is the latest
# of the PowerShell Gallery, orange when a newer one is there (its command in the tooltip), grey
# when the Gallery was not read. The Gallery is read as at the import: at most once a day, 8
# seconds at most, never when the check is off (Test-OADUCUpdateCheckSkipped). The version shows
# the add-ons loaded beside it. With an add-on whose package brings this OADUC: never the Gallery,
# as OADUC is updated with the package (Get-OADUCPackageAddOn); the add-ons that follow the Gallery
# leave its offer, and its command updates them with OADUC.
function Get-OADUCVersionStatusItem {
    [CmdletBinding()]
    [OutputType([AvaloniaStatusItem])]
    param()

    $item = [AvaloniaStatusItem]::new()
    $item.IconData = Get-OADUCIconData -Name 'info'
    $item.HasBadge = $true
    $version = Get-OADUCEditionVersion
    $package = @(Get-OADUCPackageAddOn)
    if ($package.Count) {
        $loaded = @(Get-OADUCLoadedAddOn | Where-Object Name -In @($package.Name))
        $edition = if ($loaded.Count) { $loaded[0].Edition } else { $package[0].Name -replace '^OADUC\.', '' }
        $item.Text = "OADUC $version"
        $item.ToolTip = Get-OADUCText 'OADUC {0}: updated with the package of {1}, which holds the version of OADUC it was tested with, not from the PowerShell Gallery.' $version $edition
        return $item
    }
    $installed = Get-OADUCModuleVersion
    $latest = $null
    try { if (-not (Test-OADUCUpdateCheckSkipped)) { $latest = Get-OADUCLatestGalleryVersion -Installed $installed.Version } } catch { $latest = $null }
    if ($latest -and $latest -gt $installed.Version) {
        $item.Text = Get-OADUCText 'OADUC {0}: {1} available' $installed.Version $latest
        $item.ToolTip = Get-OADUCText 'OADUC {0} is on the PowerShell Gallery: {1}, then open a new PowerShell session.' $latest (Get-OADUCUpdateCommand -InstalledPath $installed.Path -Latest $latest)
        $item.BadgeBrush = '#CA5010'
    } elseif ($latest) {
        $item.Text = "OADUC $version"
        $item.ToolTip = Get-OADUCText 'OADUC {0}: the latest version of the PowerShell Gallery.' $installed.Version
        $item.BadgeBrush = '#107C10'
    } else {
        $item.Text = "OADUC $version"
        $item.ToolTip = Get-OADUCText 'OADUC {0}: the PowerShell Gallery was not read (no network, or the check is off), the updates are unknown.' $installed.Version
    }
    $item
}
