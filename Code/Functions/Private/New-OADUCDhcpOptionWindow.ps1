<#
    The window of an option of a DHCP server, of a scope or of a reservation, as Configure Options of
    the DHCP console of Windows: the option (Router, DNS Servers, DNS Domain Name...), the type of its
    value and its values, one per line. The options set at the level are shown with their values;
    the lease (option 51) is the lease duration of the scope, not an option here. OK writes the
    option (Set-OADUCDhcpOption: the add-ons, the audit log); the window stays open with the reason
    when it is refused.
#>

function Get-OADUCDhcpOptionWindowXaml {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    @"
<Window xmlns='https://github.com/avaloniaui'
        xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml'
        Title='Configure Options' Width='520' SizeToContent='Height' CanResize='False'
        WindowStartupLocation='CenterOwner'
        Background='{DynamicResource BackgroundBrush}'
        Name='DhcpOptionWindow'>

$(Get-OADUCWindowResourceXaml)

    <StackPanel Margin='20' Spacing='8'>
        <Grid ColumnDefinitions='Auto,*' Margin='0,0,0,8'>
            <PathIcon Grid.Column='0' Data='{StaticResource Icon.settings}' Width='28' Height='28' Margin='0,0,12,0' VerticalAlignment='Center' Foreground='#0078D4'/>
            <StackPanel Grid.Column='1' Spacing='2'>
                <TextBlock Name='optionTitleTextBlock' FontSize='18' FontWeight='SemiBold' Foreground='{DynamicResource TextBrush}' TextTrimming='CharacterEllipsis'/>
                <TextBlock Name='optionLevelTextBlock' FontSize='12' TextWrapping='Wrap' Foreground='{DynamicResource SecondaryTextBrush}'/>
            </StackPanel>
        </Grid>
        <TextBlock Text='Option:'/>
        <ComboBox Name='optionComboBox' HorizontalAlignment='Stretch'/>
        <TextBlock Name='optionTypeTextBlock' FontSize='12' TextWrapping='Wrap' Foreground='{DynamicResource SecondaryTextBrush}'/>
        <TextBlock Text='Values (one per line):'/>
        <TextBox Name='optionValueTextBox' AcceptsReturn='True' TextWrapping='NoWrap' Height='110'/>
        <TextBlock Name='optionErrorTextBlock' TextWrapping='Wrap' Foreground='#C42B1C'/>
        <StackPanel Orientation='Horizontal' HorizontalAlignment='Right' Spacing='8' Margin='0,8,0,0'>
            <Button Name='optionOkButton' Content='OK' MinWidth='96' HorizontalContentAlignment='Center' IsDefault='True'/>
            <Button Name='optionCancelButton' Content='Cancel' MinWidth='96' HorizontalContentAlignment='Center' IsCancel='True'/>
        </StackPanel>
    </StackPanel>
</Window>
"@
}

# The type of the value of an option, in words.
function Get-OADUCDhcpOptionTypeText {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [hashtable]$Definition)

    $type = switch ($Definition.Type) {
        'IPv4Address' { Get-OADUCText 'IP address' }
        'String' { Get-OADUCText 'Text' }
        'UInt8' { Get-OADUCText 'Number from 0 to 255' }
        'UInt16' { Get-OADUCText 'Number from 0 to 65535' }
        default { Get-OADUCText 'Number' }
    }
    if ($Definition.Multiple) { Get-OADUCText '{0}, one or more' $type } else { $type }
}

# The window of the options of a level: $Scope (and $Reservation) or the server. $Option: its
# properties; else the first option the level has not. $Current: the options set at the level, by
# their code, shown when one is chosen. $OnSaved runs with the option written.
function New-OADUCDhcpOptionWindow {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer,
        [AllowNull()] [OADUCDhcpScope]$Scope,
        [AllowNull()] [OADUCDhcpReservation]$Reservation,
        [AllowNull()] [OADUCDhcpOption]$Option,
        [AllowEmptyCollection()] [OADUCDhcpOption[]]$Current = @(),
        [scriptblock]$OnSaved
    )

    $xaml = Get-OADUCDhcpOptionWindowXaml
    $window = [Avalonia.Markup.Xaml.AvaloniaRuntimeXamlLoader]::Parse((ConvertTo-OADUCLocalizedXaml -Xaml $xaml))
    Set-OADUCWindowIcon -Window $window
    Register-OADUCThemeWindow -Window $window
    $ui = Get-OADUCAvaloniaNamedControl -Root $window -Xaml $xaml

    # The options of the list: those the consoles name but the lease, and the one shown.
    $definitions = [System.Collections.Generic.List[hashtable]]::new()
    foreach ($each in $script:OADUCDhcpOptionDefinition) { if ($each.Id -ne 51) { $definitions.Add($each) } }
    if ($Option -and -not @($definitions | Where-Object { $_.Id -eq $Option.OptionId }).Count) { $definitions.Add((Get-OADUCDhcpOptionCatalogEntry -Id $Option.OptionId)) }
    $values = @{}
    foreach ($each in $Current) { $values[$each.OptionId] = @($each.Value) }

    $state = @{ Window = $window; Ui = $ui; DhcpServer = $DhcpServer; Scope = $Scope; Reservation = $Reservation; Definitions = $definitions; Values = $values; OnSaved = $OnSaved; Saved = $null }
    $window.Tag = $state

    $ui.optionLevelTextBlock.Text = if ($Reservation) { Get-OADUCText 'Reservation {0} of {1}' "[$($Reservation.IPAddress)] $($Reservation.Name)".TrimEnd() (Get-OADUCDhcpScopeHeader -Scope $Scope) }
    elseif ($Scope) { "$($DhcpServer.Name) - $(Get-OADUCDhcpScopeHeader -Scope $Scope)" }
    else { Get-OADUCText 'Server options of {0}' $DhcpServer.Name }
    $ui.optionComboBox.ItemsSource = @(foreach ($each in $definitions) { '{0:000} {1}' -f $each.Id, (Get-OADUCText $each.Name) })
    $index = if ($Option) { [Math]::Max(0, @($definitions | ForEach-Object { $_.Id }).IndexOf($Option.OptionId)) }
    else {
        $free = @($definitions | Where-Object { -not $values.ContainsKey($_.Id) })
        if ($free.Count) { $definitions.IndexOf($free[0]) } else { 0 }
    }
    $ui.optionComboBox.SelectedIndex = $index
    $ui.optionComboBox.IsEnabled = -not $Option
    $window.Title = if ($Option) { Get-OADUCText '{0} Properties' ('{0:000} {1}' -f $Option.OptionId, (Get-OADUCText $Option.Name)) } else { Get-OADUCText 'Configure Options' }
    $ui.optionTitleTextBlock.Text = $window.Title
    Update-OADUCDhcpOptionWindowChoice -State $state
    $ui.optionComboBox.add_SelectionChanged({ param($control) Update-OADUCDhcpOptionWindowChoice -State ([Avalonia.Controls.TopLevel]::GetTopLevel($control).Tag) })
    if ($DhcpServer.IsReadOnly -or $DhcpServer.ReadOnlyParts -contains 'Options') {
        $ui.optionOkButton.IsEnabled = $false
        $ui.optionErrorTextBlock.Text = Get-OADUCText 'The options of {0} are read here, not changed ({1}).' $DhcpServer.Name $DhcpServer.Source
    }
    $ui.optionOkButton.Add_Click({ param($control) Invoke-OADUCDhcpOptionWindowOk -State ([Avalonia.Controls.TopLevel]::GetTopLevel($control).Tag) })
    $ui.optionCancelButton.Add_Click({ param($control) [Avalonia.Controls.TopLevel]::GetTopLevel($control).Close() })
    $window.add_Opened({ param($opened) $null = $opened.Tag.Ui.optionValueTextBox.Focus() })
    $window
}

# The option chosen: the type of its value, and its values at the level when it has some.
function Update-OADUCDhcpOptionWindowChoice {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'The controls of a window.')]
    param([Parameter(Mandatory)] [hashtable]$State)

    $ui = $State.Ui
    $definition = $State.Definitions[[Math]::Max(0, $ui.optionComboBox.SelectedIndex)]
    $ui.optionTypeTextBlock.Text = Get-OADUCText 'Value: {0}' (Get-OADUCDhcpOptionTypeText -Definition $definition)
    $ui.optionValueTextBox.Text = if ($State.Values.ContainsKey($definition.Id)) { @($State.Values[$definition.Id]) -join [Environment]::NewLine } else { '' }
    $ui.optionErrorTextBlock.Text = ''
}

# OK: the option written at its level; a refusal said in the window.
function Invoke-OADUCDhcpOptionWindowOk {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable]$State)

    $ui = $State.Ui
    $ui.optionErrorTextBlock.Text = ''
    $definition = $State.Definitions[[Math]::Max(0, $ui.optionComboBox.SelectedIndex)]
    $values = @("$($ui.optionValueTextBox.Text)" -split '[\r\n,;]+' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    if (-not $values.Count) { $ui.optionErrorTextBlock.Text = Get-OADUCText 'Give a value to the option.'; return }
    $level = if ($State.Reservation) { @{ Reservation = $State.Reservation } } elseif ($State.Scope) { @{ Scope = $State.Scope } } else { @{ DhcpServer = $State.DhcpServer } }
    try {
        $saved = Set-OADUCDhcpOption @level -OptionId $definition.Id -Value $values -PassThru -ErrorAction Stop -Confirm:$false
    } catch {
        $ui.optionErrorTextBlock.Text = Get-OADUCText 'Not saved: {0}' $_.Exception.GetBaseException().Message
        Write-OADUCLogEntry -Level Error -Source 'DHCP' -Message "The option $($definition.Id) is not saved." -ErrorRecord $_
        return
    }
    $State.Saved = $saved
    if ($State.OnSaved) { & $State.OnSaved $saved }
    $State.Window.Close()
}
