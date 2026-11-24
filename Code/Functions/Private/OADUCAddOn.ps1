<#
    Add-ons of OADUC: modules installed beside it that add to it. They are called add-ons, not
    extensions: OADUC keeps the word of HGPM, where a GPO has client-side extensions.

    An add-on is a module named OADUC.<name> whose manifest tags it OADUCAddOn
    (PrivateData.PSData.Tags). It requires OADUC (RequiredModules) and, when it is imported,
    registers itself with Register-OADUCAddOn, giving the contract of the add-on points it was
    built for ($script:OADUCAddOnContract) and its hooks.
    How it requires OADUC says how both are updated (Get-OADUCAddOnCoreRequirement):
      a minimum version (ModuleVersion)  it follows the PowerShell Gallery: OADUC offers its
                  updates, and its command updates the add-ons installed from the Gallery with it;
      one version only (RequiredVersion)  its package brings that OADUC: OADUC is updated with the
                  package, and never offers the Gallery (Get-OADUCPackageAddOn).
    An add-on that does not take the OADUC loaded is refused before it is imported: PowerShell
    would load the OADUC it requires beside this one (Update-PSResource keeps the versions before).
    The core loads the add-ons installed the first time something needs them (a window, the status
    bar), in every process. An add-on that cannot be loaded, or that was built for another
    contract, is left out and said in the technical log: the consoles open without it, and the
    management of the directory never depends on it. OADUC_NO_ADDON=1 loads none (the tests).

    The hooks of the contract 1, each a scriptblock, each called in a try: an error leaves what
    OADUC does as it is.
      WindowLogo  param($Kind): the path of the image of the windows, Icon (their icon, square,
                  256 x 256) or Header (their header, shown in 44 x 44); nothing: that of OADUC.
      BeforeChange  param($Directory): called before each change of the directory (its
                  AssertWritable). Its error refuses the change, with its message: nothing is
                  written.
      AuditEntry  param($Entry): the line of the audit log before it is written (a dictionary);
                  what the add-on knows of the change goes in $Entry.Details.
    Their settings for the domain are in AddOns.<name> of the configuration of the domain
    (Get-OADUCAddOnConfiguration, Save-OADUCAddOnConfiguration), and their texts in the language
    of the interface (Get-OADUCInterfaceLanguage): public commands, the API of the add-ons
    besides their hooks, so that an add-on that follows the Gallery never calls the inside of OADUC.
    A hook added to the contract keeps it: an add-on built before the hook works as it did, and
    one that uses it requires the version of OADUC that has it.
#>

# The contract of the add-on points of this version of the core: what Register-OADUCAddOn takes
# and what the core asks of an add-on. An add-on built for another contract is not loaded.
$script:OADUCAddOnContract = 1

# The add-ons of this process: those installed (Found, looked for once), those registered or left
# out (Items), and the images of the windows they give (Logo, asked once per kind).
$script:OADUCAddOn = @{ Searched = $false; Found = @(); Loaded = $false; Items = [System.Collections.Generic.List[object]]::new(); Logo = @{} }

# The add-ons installed, not loaded: the newest version of each module OADUC.* tagged OADUCAddOn.
function Find-OADUCAddOn {
    [CmdletBinding()]
    param()

    if ($env:OADUC_NO_ADDON -eq '1') { return }
    if (-not $script:OADUCAddOn.Searched) {
        $script:OADUCAddOn.Found = @(Get-Module -ListAvailable -Name 'OADUC.*' -ErrorAction SilentlyContinue |
                Where-Object { @($_.Tags) -contains 'OADUCAddOn' } | Group-Object -Property Name |
                ForEach-Object { $_.Group | Sort-Object -Property Version -Descending | Select-Object -First 1 })
        $script:OADUCAddOn.Searched = $true
    }
    $script:OADUCAddOn.Found
}

# A version of OADUC as four numbers, the missing ones 0 (0.4 is 0.4.0.0), to compare what a
# manifest requires with the OADUC loaded; the prerelease label does not count, as for PowerShell.
function ConvertTo-OADUCCoreVersion {
    [CmdletBinding()]
    [OutputType([version])]
    param([Parameter(Mandatory)] [string]$Version)

    $parsed = [version]$Version
    [version]::new($parsed.Major, [Math]::Max($parsed.Minor, 0), [Math]::Max($parsed.Build, 0), [Math]::Max($parsed.Revision, 0))
}

# How an add-on installed requires OADUC, read in its manifest (RequiredModules), as it writes it:
# Pinned, the only version it takes (RequiredVersion); Minimum and Maximum (ModuleVersion,
# MaximumVersion, which can end with a *). All empty: it requires no version of OADUC.
function Get-OADUCAddOnCoreRequirement {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string]$Path)

    $requirement = [pscustomobject]@{ Pinned = $null; Minimum = $null; Maximum = $null }
    if ([System.IO.Path]::GetExtension($Path) -ne '.psd1') { return $requirement }
    $manifest = Import-PowerShellDataFile -LiteralPath $Path -ErrorAction Stop
    foreach ($required in @($manifest.RequiredModules)) {
        if ($required -isnot [System.Collections.IDictionary] -or $required.ModuleName -ne 'OADUC') { continue }
        if ($required.RequiredVersion) { $requirement.Pinned = "$($required.RequiredVersion)" }
        if ($required.ModuleVersion) { $requirement.Minimum = "$($required.ModuleVersion)" }
        if ($required.MaximumVersion) { $requirement.Maximum = "$($required.MaximumVersion)" }
    }
    $requirement
}

# The OADUC loaded, as four numbers.
function Get-OADUCLoadedCoreVersion {
    [CmdletBinding()]
    [OutputType([version])]
    param()

    $loaded = (Get-OADUCModuleVersion).Version
    [version]::new($loaded.Major, $loaded.Minor, $loaded.Patch, 0)
}

# Why an add-on installed cannot be loaded with the OADUC of this process, from what its manifest
# requires; nothing when it can. Imported, an add-on that requires another OADUC would make
# PowerShell load that one too, beside the OADUC of the process: it is refused before.
function Get-OADUCAddOnCoreProblem {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [object]$Module)

    $requirement = Get-OADUCAddOnCoreRequirement -Path $Module.Path
    $loaded = (Get-OADUCModuleVersion).Version
    $core = Get-OADUCLoadedCoreVersion
    $named = "$($Module.Name) $($Module.Version)"
    if ($requirement.Pinned -and (ConvertTo-OADUCCoreVersion $requirement.Pinned) -ne $core) {
        return "$named is made for OADUC $($requirement.Pinned) only (RequiredVersion), OADUC $loaded is loaded: install the package of $($Module.Name) made for OADUC $loaded. OADUC does not load a second version of itself for it."
    }
    if ($requirement.Minimum -and $core -lt (ConvertTo-OADUCCoreVersion $requirement.Minimum)) {
        return "$named needs OADUC $($requirement.Minimum) or later (ModuleVersion), OADUC $loaded is loaded: update OADUC."
    }
    if ($requirement.Maximum -and $core -gt (ConvertTo-OADUCCoreVersion $requirement.Maximum.Replace('*', "$([int]::MaxValue)"))) {
        return "$named takes OADUC $($requirement.Maximum) at most (MaximumVersion), OADUC $loaded is loaded: update $($Module.Name)."
    }
}

# A copy of settings of an add-on: its tables and its lists copied too, the other values as they
# are (texts, numbers, booleans).
function Copy-OADUCAddOnSetting {
    [CmdletBinding()]
    param([AllowNull()] [object]$Value)

    if ($Value -is [System.Collections.IDictionary]) {
        $copy = @{}
        foreach ($key in $Value.Keys) { $copy[$key] = Copy-OADUCAddOnSetting -Value $Value[$key] }
        return $copy
    }
    if ($Value -is [System.Collections.IList]) {
        # The comma keeps a list of one, or an empty one, a list.
        return , @(foreach ($item in $Value) { Copy-OADUCAddOnSetting -Value $item })
    }
    $Value
}

# The add-ons installed whose package brings the OADUC loaded: their manifest requires it, and it
# only (RequiredVersion). OADUC is updated with their package, never from the PowerShell Gallery.
function Get-OADUCPackageAddOn {
    [CmdletBinding()]
    param()

    $core = Get-OADUCLoadedCoreVersion
    foreach ($module in @(Find-OADUCAddOn)) {
        try {
            $pinned = (Get-OADUCAddOnCoreRequirement -Path $module.Path).Pinned
            if ($pinned -and (ConvertTo-OADUCCoreVersion $pinned) -eq $core) { $module }
        } catch {
            Write-Verbose "The manifest of $($module.Name) cannot be read: $($_.Exception.GetBaseException().Message)"
        }
    }
}

# The add-ons installed that follow the PowerShell Gallery: their manifest requires no one version
# of OADUC. The update of OADUC updates them with it.
function Get-OADUCGalleryAddOn {
    [CmdletBinding()]
    param()

    foreach ($module in @(Find-OADUCAddOn)) {
        try {
            if (-not (Get-OADUCAddOnCoreRequirement -Path $module.Path).Pinned) { $module }
        } catch {
            Write-Verbose "The manifest of $($module.Name) cannot be read: $($_.Exception.GetBaseException().Message)"
        }
    }
}

# An add-on registered, or left out with the reason why.
function Add-OADUCAddOnItem {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string]$Name,
        [version]$Version,
        [string]$Edition,
        [int]$Contract,
        [Parameter(Mandatory)] [ValidateSet('Loaded', 'Refused', 'Failed')] [string]$State,
        [string]$Reason,
        [string]$Path,
        [scriptblock]$WindowLogo,
        [scriptblock]$BeforeChange,
        [scriptblock]$AuditEntry
    )

    $known = @($script:OADUCAddOn.Items | Where-Object Name -EQ $Name)
    foreach ($item in $known) { [void]$script:OADUCAddOn.Items.Remove($item) }
    $script:OADUCAddOn.Items.Add([pscustomobject]@{
            PSTypeName = 'OADUC.AddOn'
            Name = $Name
            Edition = $(if ($Edition) { $Edition } else { $Name })
            Version = $Version
            Contract = $Contract
            State = $State
            Reason = $Reason
            Path = $Path
            WindowLogo = $WindowLogo
            BeforeChange = $BeforeChange
            AuditEntry = $AuditEntry
        })
    # The images asked before are asked again with this add-on.
    $script:OADUCAddOn.Logo = @{}
}

# Loads the add-ons installed, once in a process. Never throws: an add-on left out is said in the
# technical log.
function Initialize-OADUCAddOn {
    [CmdletBinding()]
    param()

    if ($script:OADUCAddOn.Loaded) { return }
    $script:OADUCAddOn.Loaded = $true
    foreach ($module in @(Find-OADUCAddOn)) {
        # Imported already: it registered itself.
        if (@($script:OADUCAddOn.Items | Where-Object Name -EQ $module.Name).Count) { continue }
        $problem = $null
        try {
            $problem = Get-OADUCAddOnCoreProblem -Module $module
        } catch {
            Add-OADUCAddOnItem -Name $module.Name -Version $module.Version -State Failed -Path $module.ModuleBase -Reason "Its manifest cannot be read: $($_.Exception.GetBaseException().Message)"
        }
        if ($problem) {
            # Never imported: PowerShell would load the OADUC it requires beside this one.
            Add-OADUCAddOnItem -Name $module.Name -Version $module.Version -State Refused -Path $module.ModuleBase -Reason $problem
        } elseif (-not @($script:OADUCAddOn.Items | Where-Object Name -EQ $module.Name).Count) {
            try {
                # Global: its commands are those of the session, as if the user had imported it.
                Import-Module -Name $module.Path -Global -ErrorAction Stop -WarningAction SilentlyContinue -Verbose:$false
                if (-not @($script:OADUCAddOn.Items | Where-Object Name -EQ $module.Name).Count) {
                    Add-OADUCAddOnItem -Name $module.Name -Version $module.Version -State Failed -Path $module.ModuleBase -Reason 'It did not register itself (Register-OADUCAddOn).'
                }
            } catch {
                # A contract refused by Register-OADUCAddOn keeps its reason.
                $refused = @($script:OADUCAddOn.Items | Where-Object { $_.Name -eq $module.Name -and $_.State -eq 'Refused' })
                if (-not $refused.Count) {
                    Add-OADUCAddOnItem -Name $module.Name -Version $module.Version -State Failed -Path $module.ModuleBase -Reason $_.Exception.GetBaseException().Message
                }
            }
        }
        $item = @($script:OADUCAddOn.Items | Where-Object Name -EQ $module.Name)[0]
        if ($item.State -ne 'Loaded') {
            Write-OADUCLogEntry -Level Warning -Source 'Add-ons' -Message "The add-on $($module.Name) $($module.Version) is not loaded: $($item.Reason) The consoles open without it." -Detail ([ordered]@{ Path = $module.ModuleBase })
        }
    }
}

# The add-ons of this process: loaded, refused or failed, with the reason why (the About of the launcher).
function Get-OADUCAddOnState {
    [CmdletBinding()]
    param()

    Initialize-OADUCAddOn
    @($script:OADUCAddOn.Items)
}

# The add-ons loaded, for their hooks and their version.
function Get-OADUCLoadedAddOn {
    [CmdletBinding()]
    param()

    @(Get-OADUCAddOnState | Where-Object State -EQ 'Loaded')
}

# The version of OADUC with those of the add-ons loaded, as the consoles and the reports show it:
# 0.3.0, or 0.3.0 + Contoso 0.3.0.1.
function Get-OADUCEditionVersion {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    $text = "$((Get-OADUCModuleVersion).Version)"
    foreach ($addOn in @(Get-OADUCLoadedAddOn)) { $text += " + $($addOn.Edition) $($addOn.Version)" }
    $text
}

# The image of the windows an add-on gives (its hook WindowLogo), asked once per kind: the path of
# a file, or $null for the one of OADUC (no add-on, no file, an error said in the technical log).
function Get-OADUCAddOnWindowLogo {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [ValidateSet('Icon', 'Header')] [string]$Kind)

    Initialize-OADUCAddOn
    if ($script:OADUCAddOn.Logo.ContainsKey($Kind)) { return $script:OADUCAddOn.Logo[$Kind] }
    $path = $null
    foreach ($addOn in @(Get-OADUCLoadedAddOn | Where-Object WindowLogo)) {
        try {
            $given = "$(& $addOn.WindowLogo $Kind)"
            if ($given -and (Test-Path -LiteralPath $given -PathType Leaf)) { $path = (Get-Item -LiteralPath $given).FullName; break }
            if ($given) { Write-OADUCLogEntry -Level Warning -Source 'Add-ons' -Message "The image $Kind of $($addOn.Edition) is not a file: $given. The one of OADUC is kept." }
        } catch {
            Write-OADUCLogEntry -Level Warning -Source 'Add-ons' -Message "The image $Kind of $($addOn.Edition) cannot be read: $($_.Exception.GetBaseException().Message) The one of OADUC is kept." -ErrorRecord $_
        }
    }
    $script:OADUCAddOn.Logo[$Kind] = $path
    $path
}

# Before a change of the directory (OADUCDirectory.AssertWritable): each add-on may refuse it
# (its hook BeforeChange throws), with its message; the change is not made.
function Invoke-OADUCAddOnBeforeChange {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [object]$Directory)

    foreach ($addOn in @(Get-OADUCLoadedAddOn | Where-Object BeforeChange)) {
        try {
            $null = & $addOn.BeforeChange $Directory
        } catch {
            $message = $_.Exception.GetBaseException().Message
            Write-OADUCLogEntry -Level Warning -Source 'Add-ons' -Message "A change of $($Directory.DomainName) is refused by $($addOn.Edition): $message"
            throw $message
        }
    }
}

# The line of the audit log as the add-ons complete it (their hook AuditEntry), each in turn; an
# add-on that fails leaves it as it was.
function Invoke-OADUCAddOnAuditEntry {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [System.Collections.IDictionary]$Entry)

    foreach ($addOn in @(Get-OADUCLoadedAddOn | Where-Object AuditEntry)) {
        try {
            $null = & $addOn.AuditEntry $Entry
        } catch {
            Write-OADUCLogEntry -Level Warning -Source 'Add-ons' -Message "The line of the audit log is not completed by $($addOn.Edition): $($_.Exception.GetBaseException().Message)" -ErrorRecord $_
        }
    }
}

