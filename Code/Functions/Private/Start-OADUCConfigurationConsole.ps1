<#
    Private implementation of Show-OADUCConfiguration: the window of the configuration of OADUC for
    a domain (SYSVOL\<domain>\OADUC\Configuration.psd1, read by every console of the domain). The
    list: each setting with its value, its default and where the value comes from (the domain, or
    the default of the module). The setting selected: its description, its value in a check box, a
    list or a text, the groups of a list of groups chosen in the domain (Add groups...); Set the
    value keeps it once the whole configuration is checked, Use the default takes it out; Save
    writes the configuration of the domain, which only its administrators can (the others see it).
    Closing with changes not saved asks once more. The roles (Delegation.Roles) and the DHCP
    servers (Dhcp.Servers) are not listed: the console Delegation and Roles and the console DHCP
    define them, and they are kept as they are.

    The functions and handlers live in the scope of this function, its state in the hashtable
    $config (a handler that assigns a variable changes only its own copy of it); its variables have
    names of their own ($configUi, $configWindow): the block the window Select calls back runs
    under its functions.

    -OnShown exists for the GUI tests, as for the other windows: the scriptblock receives a
    hashtable of the named controls and of the state, runs inside the loop once the window is
    shown, and the window is then closed.
#>

function Start-OADUCConfigurationConsole {
    [CmdletBinding()]
    param(
        # The domain (Get-OADUCDirectory, Import-OADUCDirectory); $null when it could not be read.
        [AllowNull()] [OADUCDirectory]$Directory,

        # Why the domain could not be read.
        [string]$DirectoryError,

        # Language of the interface; English by default, so that the tests do not depend on the
        # language of the computer: Show-OADUCConfiguration gives the one of the session.
        [string]$Language = 'en-US',

        [scriptblock]$OnShown
    )

    Initialize-OADUCAvaloniaRuntime
    $null = Set-OADUCLanguage -Language $Language

    $xaml = Get-OADUCConfigurationConsoleXaml
    $configWindow = [Avalonia.Markup.Xaml.AvaloniaRuntimeXamlLoader]::Parse((ConvertTo-OADUCLocalizedXaml -Xaml $xaml))
    Set-OADUCWindowIcon -Window $configWindow
    $configUi = Get-OADUCAvaloniaNamedControl -Root $configWindow -Xaml $xaml
    $configUi.logoImage.Source = New-OADUCLogoBitmap
    $configRed = [Avalonia.Media.SolidColorBrush]::new([Avalonia.Media.Color]::Parse('#D13438'))
    $configGreen = [Avalonia.Media.SolidColorBrush]::new([Avalonia.Media.Color]::Parse('#107C10'))

    # Directory: the domain; Values: the settings the domain sets, by key, as changed (Save writes
    # them); Settings: each setting with its value; CanSave: the account writes the configuration;
    # Dirty: changes not saved; CloseAsked: closing asked once with changes not saved; Saved: saved
    # once; Closing: the tests close it; SelectWindow: the window Select of the groups, open.
    $config = @{
        Directory = $Directory; DirectoryError = $DirectoryError; Values = @{}; Settings = @(); CanSave = $false; Dirty = $false; CloseAsked = $false; Saved = $false
        Closing = $false; SelectWindow = $null; VersionItems = @(Get-OADUCVersionStatusItem)
    }

    # A value in words: Yes or No, (empty), or its text.
    function Get-ConfigText {
        param($Value)
        if ($Value -is [bool]) { Get-OADUCText $(if ($Value) { 'Yes' } else { 'No' }) } elseif ("$Value" -eq '') { Get-OADUCText '(empty)' } else { "$Value" }
    }

    # What a change did under the lists: done (green), why not (red), or to be saved.
    function Show-ConfigStatus {
        param([string]$Text, [switch]$Problem, [switch]$Done)
        $configUi.statusTextBlock.Text = $Text
        if ($Problem) { $configUi.statusTextBlock.Foreground = $configRed }
        elseif ($Done) { $configUi.statusTextBlock.Foreground = $configGreen }
        else { $configUi.statusTextBlock.ClearValue([Avalonia.Controls.TextBlock]::ForegroundProperty) }
    }

    # The configuration of the domain read again, as it has it now: its values.
    function Read-ConfigValue {
        $config.Values = @{}
        $config.Dirty = $false
        if (-not $config.Directory) { return }
        Use-OADUCDomainConfiguration -Directory $config.Directory -Force
        foreach ($setting in @(Get-OADUCConfigurationSetting)) { if ($setting.IsSet) { $config.Values[$setting.Key] = $setting.Value } }
    }

    # The subtitle, the file of the configuration and whether the account saves it, the banners and
    # the status bar.
    function Update-ConfigHeader {
        $directory = $config.Directory
        $state = Get-OADUCConfigurationState
        $config.CanSave = [bool]($directory -and -not $directory.IsReadOnly -and $directory.IsDomainAdministrator)
        $configUi.subtitleTextBlock.Text = if (-not $directory) { Get-OADUCText 'The domain could not be read: {0}' $config.DirectoryError }
        elseif ($directory.IsDemonstration) { Get-OADUCText 'Demonstration: the sample domain {0}' $directory.DomainName }
        elseif ($directory -is [OADUCLdapDirectory]) {
            (Get-OADUCText '{0} - {1} ({2})' $directory.DomainName $directory.Server $directory.ServerType) + $(if ($directory.Account) { ' - ' + (Get-OADUCText 'Connected as {0}' $directory.Account) })
        } else { Get-OADUCText '{0} - read from a file' $directory.DomainName }
        $configUi.pathTextBlock.Text = if (-not $directory) { '' } else {
            (Get-OADUCText $(if ($state.Exists) { 'For every console of the domain: {0}.' } else { 'For every console of the domain: {0} (not created yet).' }) $state.Path) + $(
                if ($directory.IsReadOnly) { ' ' + (Get-OADUCText 'This directory cannot be written: the configuration is shown, not saved.') }
                elseif (-not $directory.IsDomainAdministrator) { ' ' + (Get-OADUCText 'Only the administrators of the domain change it: the configuration is shown, not saved.') })
        }
        $configUi.demoBanner.IsVisible = [bool]($directory -and $directory.IsDemonstration)
        $problem = if (-not $directory) { Get-OADUCText 'The domain could not be read: {0}' $config.DirectoryError }
        elseif ($state.Problem) { Get-OADUCText 'The configuration of the domain is not used, the consoles take the defaults of the module: {0}' $state.Problem }
        $configUi.errorBanner.IsVisible = [bool]$problem
        $configUi.errorBannerTextBlock.Text = "$problem"
        $configUi.saveButton.IsEnabled = $config.CanSave
        $configUi.statusBarList.ItemsSource = @(Get-OADUCStatusBarItem -Platform (Get-OADUCPlatform) -Directory $directory -DirectoryError $config.DirectoryError) + @($config.VersionItems)
    }

    # The list of the settings with the values as changed; $Select selected.
    function Update-ConfigList {
        param([string]$Select)
        $config.Settings = @(Get-OADUCConfigurationSetting -Override $config.Values | Where-Object Key -NotIn 'Delegation.Roles', 'Dhcp.Servers')
        $rows = [AvaloniaConfigurationRow[]]@(foreach ($setting in $config.Settings) {
                [AvaloniaConfigurationRow]@{
                    Key = $setting.Key
                    Value = Get-OADUCText 'Value: {0}' (Get-ConfigText $setting.Value)
                    Default = Get-OADUCText 'Default: {0}' (Get-ConfigText $setting.Default)
                    Source = Get-OADUCText $(if ($setting.IsSet) { 'Set for the domain' } else { 'Default' })
                    SourceBrush = if ($setting.IsSet) { '#0F6CBD' } else { '#8A8886' }
                    Setting = $setting
                }
            })
        $configUi.settingsList.ItemsSource = $rows
        $selected = if ($Select) { $rows | Where-Object Key -EQ $Select | Select-Object -First 1 }
        $configUi.settingsList.SelectedItem = $selected
        Show-ConfigSetting -Key $(if ($selected) { $selected.Key })
    }

    # The setting selected: its description, its default and its value, in the control of its kind.
    function Show-ConfigSetting {
        param([string]$Key)
        $setting = if ($Key) { $config.Settings | Where-Object Key -EQ $Key | Select-Object -First 1 }
        $configUi.noSettingTextBlock.IsVisible = -not $setting
        $configUi.settingPanel.IsVisible = [bool]$setting
        if (-not $setting) { return }
        $configUi.settingKeyTextBlock.Text = $setting.Key
        $configUi.settingDescriptionTextBlock.Text = if ($setting.Description) { Get-OADUCText $setting.Description } else { '' }
        $configUi.settingDefaultTextBlock.Text = (Get-OADUCText 'Default: {0}' (Get-ConfigText $setting.Default)) + ' - ' + (Get-OADUCText $(if ($setting.IsSet) { 'Set for the domain' } else { 'Default' }))
        $configUi.valueCheckBox.IsVisible = $setting.Kind -eq 'Bool'
        $configUi.valueComboBox.IsVisible = $setting.Kind -eq 'Choice'
        $configUi.valueTextBox.IsVisible = $setting.Kind -eq 'Text'
        $configUi.groupsButton.IsVisible = [bool]$setting.IsGroupList
        switch ($setting.Kind) {
            'Bool' { $configUi.valueCheckBox.IsChecked = [bool]$setting.Value }
            'Choice' {
                $configUi.valueComboBox.ItemsSource = [string[]]@($setting.Choices)
                $configUi.valueComboBox.SelectedItem = "$($setting.Value)"
            }
            default { $configUi.valueTextBox.Text = "$($setting.Value)" }
        }
        foreach ($name in 'valueCheckBox', 'valueComboBox', 'valueTextBox', 'groupsButton', 'setButton') { $configUi[$name].IsEnabled = $config.CanSave }
        $configUi.removeButton.IsEnabled = $config.CanSave -and $setting.IsSet
    }

    # The setting selected, $null without one.
    function Get-ConfigSelected {
        $row = $configUi.settingsList.SelectedItem
        if ($row) { $row.Setting }
    }

    # Set the value: the value of the control kept for the domain once the whole configuration is
    # checked (a number for a setting whose default is a number); saved by Save.
    function Set-ConfigValue {
        $setting = Get-ConfigSelected
        if (-not $setting -or -not $config.CanSave) { return }
        $value = switch ($setting.Kind) {
            'Bool' { [bool]$configUi.valueCheckBox.IsChecked }
            'Choice' { "$($configUi.valueComboBox.SelectedItem)" }
            default {
                $text = "$($configUi.valueTextBox.Text)".Trim()
                $number = 0
                if ($setting.Default -is [int] -and [int]::TryParse($text, [ref]$number)) { $number } else { $text }
            }
        }
        $values = @{}
        foreach ($name in $config.Values.Keys) { $values[$name] = $config.Values[$name] }
        $values[$setting.Key] = $value
        $defaults = Import-PowerShellDataFile -LiteralPath (Get-OADUCDefaultConfigurationPath)
        $problems = @(Test-OADUCConfiguration -Configuration (Merge-OADUCConfiguration -Base $defaults -Override (ConvertFrom-OADUCFlatConfiguration -Flat $values)))
        if ($problems.Count) { Show-ConfigStatus -Text ($problems -join ' ') -Problem; return }
        $config.Values[$setting.Key] = $value
        $config.Dirty = $true
        $config.CloseAsked = $false
        Update-ConfigList -Select $setting.Key
        Show-ConfigStatus -Text (Get-OADUCText '{0} = {1}: not saved yet.' $setting.Key (Get-ConfigText $value))
    }

    # Use the default: the setting taken out of the configuration of the domain.
    function Remove-ConfigValue {
        $setting = Get-ConfigSelected
        if (-not $setting -or -not $config.CanSave -or -not $config.Values.ContainsKey($setting.Key)) { return }
        $config.Values.Remove($setting.Key)
        $config.Dirty = $true
        $config.CloseAsked = $false
        Update-ConfigList -Select $setting.Key
        Show-ConfigStatus -Text (Get-OADUCText '{0} taken out of the configuration of the domain: its default applies. Not saved yet.' $setting.Key)
    }

    # Add groups...: the groups chosen in the domain added to the names of the text (not twice).
    function Add-ConfigGroup {
        $setting = Get-ConfigSelected
        if (-not $setting -or -not $config.Directory -or -not $config.CanSave) { return }
        if ($config.SelectWindow -and $config.SelectWindow.IsVisible) { $config.SelectWindow.Activate(); return }
        $select = New-OADUCSelectObjectWindow -Directory $config.Directory -Type Group -Title (Get-OADUCText 'Select Groups') `
            -Message (Get-OADUCText 'The groups to add to {0}:' $setting.Key) -Context $setting -OnAccept {
                param($Chosen, $Context)
                $names = [System.Collections.Generic.List[string]]::new()
                foreach ($name in @("$($configUi.valueTextBox.Text)" -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })) { if (-not $names.Contains($name)) { $names.Add($name) } }
                foreach ($group in $Chosen) { if (-not @($names | Where-Object { $_ -eq $group.Name }).Count) { $names.Add($group.Name) } }
                $configUi.valueTextBox.Text = $names -join ', '
                Show-ConfigStatus -Text (Get-OADUCText 'Set the value to keep the groups of {0}.' $Context.Key)
            }
        $config.SelectWindow = $select
        $select.Show($configWindow)
    }

    # Save: the configuration of the domain written with the values as changed, then read again.
    function Save-ConfigValue {
        if (-not $config.CanSave) { return }
        try {
            Save-OADUCDomainConfiguration -Directory $config.Directory -Values $config.Values -Confirm:$false
        } catch {
            Write-OADUCLogEntry -Level Error -Source 'Configuration' -Message "The configuration of $($config.Directory.DomainName) is not saved." -ErrorRecord $_
            Show-ConfigStatus -Text (Get-OADUCText 'Not saved: {0}' $_.Exception.GetBaseException().Message) -Problem
            return
        }
        Write-OADUCLogEntry -Level Information -Source 'Configuration' -Message "The configuration of $($config.Directory.DomainName) is saved: $(@($config.Values.Keys | Sort-Object) -join ', ')."
        $selected = Get-ConfigSelected
        Read-ConfigValue
        $config.Saved = $true
        Update-ConfigHeader
        Update-ConfigList -Select $(if ($selected) { $selected.Key })
        Show-ConfigStatus -Done -Text (Get-OADUCText 'Saved: {0}. The consoles open take it when they read the domain again (Refresh).' $config.Directory.GetConfigurationPath())
    }

    # Theme: the one of the session, the same in every window (OADUCTheme.ps1).
    Register-OADUCThemeWindow -Window $configWindow -ToggleText $configUi.themeToggleText -ToggleIcon $configUi.themeToggleIcon
    $configUi.themeToggleButton.Add_Click({ Switch-OADUCTheme })
    $configUi.settingsList.add_SelectionChanged({
            $row = $configUi.settingsList.SelectedItem
            Show-ConfigSetting -Key $(if ($row) { $row.Key })
        })
    $configUi.setButton.Add_Click({ Set-ConfigValue })
    $configUi.removeButton.Add_Click({ Remove-ConfigValue })
    $configUi.groupsButton.Add_Click({ Add-ConfigGroup })
    $configUi.saveButton.Add_Click({ Save-ConfigValue })
    # Closing with changes not saved asks once more.
    $configWindow.add_Closing({
            param($closing, $e)
            if ($config.Dirty -and -not $config.CloseAsked -and -not $config.Closing) {
                $e.Cancel = $true
                $config.CloseAsked = $true
                Show-ConfigStatus -Text (Get-OADUCText 'Your changes are not saved: Save them, or close again to drop them.') -Problem
            }
        })

    Read-ConfigValue
    Update-ConfigHeader
    Update-ConfigList
    Show-OADUCWindow -Window $configWindow

    $onShownState = @{ Error = $null }
    if ($OnShown) {
        $controls = @{
            Window = $configWindow; Config = $config; SetValue = ${function:Set-ConfigValue}; RemoveValue = ${function:Remove-ConfigValue}; AddGroups = ${function:Add-ConfigGroup}
            Save = ${function:Save-ConfigValue}; ShowSetting = ${function:Show-ConfigSetting}
        }
        foreach ($controlName in $configUi.Keys) { $controls[$controlName] = $configUi[$controlName] }
        [Avalonia.Threading.Dispatcher]::UIThread.Post([System.Action] {
                try { & $OnShown $controls } catch { $onShownState.Error = $_ } finally {
                    if ($config.SelectWindow -and $config.SelectWindow.IsVisible) { $config.SelectWindow.Close() }
                    $config.Closing = $true
                    $configWindow.Close()
                }
            })
    }

    Invoke-OADUCWindowLoop -Window $configWindow -KeepOpenOnError:(-not $OnShown)

    if ($onShownState.Error) { throw $onShownState.Error }
}
