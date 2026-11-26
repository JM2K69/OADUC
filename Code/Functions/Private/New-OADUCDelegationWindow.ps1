<#
    The window Delegation of Control of the console of the users and computers, as the Delegation of
    Control Wizard of Active Directory Users and Computers on one page: the users and groups the
    control of a container is delegated to (Add... in the window Select, Remove), and the tasks
    (Get-OADUCDelegationTask), those of LAPS when the schema of the forest has LAPS. OK sets the
    entries of each task for each account on the container (OADUCDirectory.AddPermission: the
    add-ons, the audit log); a refusal is said in the window, which stays open.
#>

function Get-OADUCDelegationWindowXaml {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    @"
<Window xmlns='https://github.com/avaloniaui'
        xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml'
        Title='Delegation of Control Wizard'
        Width='640' Height='680' MinWidth='520' MinHeight='520'
        WindowStartupLocation='CenterOwner'
        Background='{DynamicResource BackgroundBrush}'
        Name='DelegationWindow'>

$(Get-OADUCWindowResourceXaml)

    <Grid RowDefinitions='Auto,Auto,Auto,Auto,Auto,*,Auto,Auto' Margin='20'>
        <TextBlock Grid.Row='0' Name='delegationMessageTextBlock' TextWrapping='Wrap' Margin='0,0,0,12' Foreground='{DynamicResource TextBrush}'/>
        <TextBlock Grid.Row='1' Text='Users or groups:' FontWeight='SemiBold' Margin='0,0,0,6'/>
        <Grid Grid.Row='2' ColumnDefinitions='*,Auto' Margin='0,0,0,12'>
            <ListBox Grid.Column='0' Name='delegationPrincipalList' Height='120' SelectionMode='Multiple'/>
            <StackPanel Grid.Column='1' Spacing='8' Margin='8,0,0,0'>
                <Button Name='delegationAddButton' Content='Add...' MinWidth='96' HorizontalContentAlignment='Center'/>
                <Button Name='delegationRemoveButton' Content='Remove' MinWidth='96' HorizontalContentAlignment='Center'/>
            </StackPanel>
        </Grid>
        <TextBlock Grid.Row='3' Text='Delegate the following common tasks:' FontWeight='SemiBold' Margin='0,0,0,6'/>
        <TextBlock Grid.Row='4' Name='delegationLapsTextBlock' TextWrapping='Wrap' FontSize='12' Margin='0,0,0,6' Foreground='{DynamicResource SecondaryTextBrush}' IsVisible='False'/>
        <Border Grid.Row='5' BorderBrush='{DynamicResource BorderBrush}' BorderThickness='1' CornerRadius='4'>
            <ScrollViewer>
                <StackPanel Name='delegationTaskPanel' Margin='10' Spacing='6'/>
            </ScrollViewer>
        </Border>
        <TextBlock Grid.Row='6' Name='delegationErrorTextBlock' TextWrapping='Wrap' Foreground='#C42B1C' Margin='0,8,0,0' IsVisible='False'/>
        <StackPanel Grid.Row='7' Orientation='Horizontal' HorizontalAlignment='Right' Spacing='8' Margin='0,12,0,0'>
            <Button Name='delegationOkButton' Content='OK' MinWidth='96' HorizontalContentAlignment='Center' IsDefault='True'/>
            <Button Name='delegationCancelButton' Content='Cancel' MinWidth='96' HorizontalContentAlignment='Center' IsCancel='True'/>
        </StackPanel>
    </Grid>
</Window>
"@
}

# The window Delegation of Control of $Container of $Directory, not shown: its owner shows it.
# $OnDone runs once the control is delegated, with $Context.
function New-OADUCDelegationWindow {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [Parameter(Mandatory)] [OADUCContainer]$Container,
        [scriptblock]$OnDone,
        [object]$Context
    )

    $xaml = Get-OADUCDelegationWindowXaml
    $window = [Avalonia.Markup.Xaml.AvaloniaRuntimeXamlLoader]::Parse((ConvertTo-OADUCLocalizedXaml -Xaml $xaml))
    Set-OADUCWindowIcon -Window $window
    Register-OADUCThemeWindow -Window $window
    $ui = Get-OADUCAvaloniaNamedControl -Root $window -Xaml $xaml
    $folder = Get-OADUCContainerPath -DistinguishedName $Container.DistinguishedName -DomainName $Directory.DomainName
    $window.Title = Get-OADUCText 'Delegation of Control: {0}' $Container.Name
    $ui.delegationMessageTextBlock.Text = Get-OADUCText 'Delegate the control of the objects in {0} to the users or groups below, for the tasks checked.' $folder
    $state = @{ Window = $window; Ui = $ui; Directory = $Directory; Container = $Container; OnDone = $OnDone; Context = $Context; Done = $false
        Principals = [System.Collections.Generic.List[hashtable]]::new(); Tasks = [ordered]@{}; SelectWindow = $null }
    $window.Tag = $state

    # The tasks; those of LAPS when the schema has LAPS.
    $laps = try { @($Directory.GetLapsSchema()).Count -gt 0 } catch { $false }
    foreach ($task in Get-OADUCDelegationTaskList) {
        if ($task.IsLaps -and -not $laps) { continue }
        $box = [Avalonia.Controls.CheckBox]::new()
        $box.Content = $task.Text
        $state.Tasks[$task.Name] = $box
        $ui.delegationTaskPanel.Children.Add($box)
    }
    if (-not $laps) {
        $ui.delegationLapsTextBlock.Text = Get-OADUCText 'The schema of the forest has no LAPS: its tasks are not offered.'
        $ui.delegationLapsTextBlock.IsVisible = $true
    }
    foreach ($control in 'delegationAddButton', 'delegationRemoveButton', 'delegationOkButton', 'delegationCancelButton') { $ui[$control].Tag = $state }
    $ui.delegationAddButton.Add_Click({ param($control) Show-OADUCDelegationSelect -State $control.Tag })
    $ui.delegationRemoveButton.Add_Click({ param($control) Remove-OADUCDelegationPrincipal -State $control.Tag })
    $ui.delegationOkButton.Add_Click({ param($control) Invoke-OADUCDelegationOk -State $control.Tag })
    $ui.delegationCancelButton.Add_Click({ param($control) $control.Tag.Window.Close() })
    $window
}

# The accounts of the window, listed again.
function Update-OADUCDelegationPrincipal {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable]$State)

    $State.Ui.delegationPrincipalList.ItemsSource = [string[]]@($State.Principals | ForEach-Object { $_.Name })
}

# Add...: users and groups chosen among those of the domain, each one once.
function Show-OADUCDelegationSelect {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable]$State)

    $select = New-OADUCSelectObjectWindow -Directory $State.Directory -Type User, Group, Computer -Title (Get-OADUCText 'Select Users, Computers, or Groups') `
        -Message (Get-OADUCText 'The users or groups to delegate the control to:') -Context $State -OnAccept {
            param($Chosen, $Context)
            foreach ($account in @($Chosen)) {
                if (-not $account.ObjectSid -or @($Context.Principals | Where-Object { $_.Sid -eq $account.ObjectSid }).Count) { continue }
                $name = if ($account.PSObject.Properties['SamAccountName'] -and $account.SamAccountName) { $account.SamAccountName } else { $account.Name }
                $Context.Principals.Add(@{ Name = $(if ($Context.Directory.NetBiosName) { "$($Context.Directory.NetBiosName)\$name" } else { $name }); Sid = $account.ObjectSid })
            }
            Update-OADUCDelegationPrincipal -State $Context
        }
    $State.SelectWindow = $select
    $select.Show($State.Window)
}

# Remove: the accounts selected in the list, out of it.
function Remove-OADUCDelegationPrincipal {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'A list of a window.')]
    param([Parameter(Mandatory)] [hashtable]$State)

    $selected = @($State.Ui.delegationPrincipalList.SelectedItems)
    for ($i = $State.Principals.Count - 1; $i -ge 0; $i--) { if ($selected -contains $State.Principals[$i].Name) { $State.Principals.RemoveAt($i) } }
    Update-OADUCDelegationPrincipal -State $State
}

# OK: the entries of each task checked set for each account (SELF for the task of the computers
# themselves); closed once done, open with why not.
function Invoke-OADUCDelegationOk {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable]$State)

    $ui = $State.Ui
    $ui.delegationErrorTextBlock.IsVisible = $false
    $tasks = @($State.Tasks.Keys | Where-Object { $State.Tasks[$_].IsChecked })
    $forAccounts = @($tasks | Where-Object { -not $script:OADUCDelegationTask[$_].Self })
    $problem = if (-not $tasks.Count) { Get-OADUCText 'Check at least one task.' }
    elseif ($forAccounts.Count -and -not $State.Principals.Count) { Get-OADUCText 'Add the users or groups to delegate the control to.' }
    if ($problem) {
        $ui.delegationErrorTextBlock.Text = $problem
        $ui.delegationErrorTextBlock.IsVisible = $true
        return
    }
    try {
        foreach ($task in $tasks) {
            $sids = if ($script:OADUCDelegationTask[$task].Self) { @('S-1-5-10') } else { @($State.Principals | ForEach-Object { $_.Sid }) }
            foreach ($sid in $sids) { $null = $State.Directory.AddPermission($State.Container, @(Get-OADUCDelegationAce -Directory $State.Directory -Task $task -Sid $sid)) }
        }
        if ($State.OnDone) { & $State.OnDone $State.Context }
    } catch {
        $ui.delegationErrorTextBlock.Text = $_.Exception.GetBaseException().Message
        $ui.delegationErrorTextBlock.IsVisible = $true
        Write-OADUCLogEntry -Level Error -Source 'Users and Computers' -Message "The control of $($State.Container.DistinguishedName) cannot be delegated." -ErrorRecord $_
        return
    }
    $State.Done = $true
    $State.Window.Close()
}
