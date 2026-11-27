<#
    The window of a role of the delegation of control, opened from the window Delegation of Control
    by an administrator of the domain (New role..., Edit role...): its name, its description, the
    tasks it gives (Get-OADUCDelegationTask) and permissions of its own, each one made in the window
    of an entry without its account (the account is the one the role is granted to). OK writes the
    roles of the domain to its configuration (Delegation.Roles); a refusal is said in the window,
    which stays open.
#>

function Get-OADUCDelegationRoleWindowXaml {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    @"
<Window xmlns='https://github.com/avaloniaui'
        xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml'
        Title='Role'
        Width='680' Height='760' MinWidth='540' MinHeight='560'
        WindowStartupLocation='CenterOwner'
        Background='{DynamicResource BackgroundBrush}'
        Name='DelegationRoleWindow'>

$(Get-OADUCWindowResourceXaml)

    <Grid RowDefinitions='Auto,Auto,*,Auto,Auto,Auto,Auto,Auto' Margin='20'>
        <Grid Grid.Row='0' ColumnDefinitions='Auto,*' RowDefinitions='Auto,Auto' Margin='0,0,0,12'>
            <TextBlock Grid.Row='0' Grid.Column='0' Text='Name:' VerticalAlignment='Center' Margin='0,0,12,8'/>
            <TextBox Grid.Row='0' Grid.Column='1' Name='roleNameTextBox' Margin='0,0,0,8' Watermark='Helpdesk, Phone book...'/>
            <TextBlock Grid.Row='1' Grid.Column='0' Text='Description:' VerticalAlignment='Center' Margin='0,0,12,0'/>
            <TextBox Grid.Row='1' Grid.Column='1' Name='roleDescriptionTextBox'/>
        </Grid>
        <TextBlock Grid.Row='1' Text='Tasks of the role:' FontWeight='SemiBold' Margin='0,0,0,6'/>
        <Border Grid.Row='2' BorderBrush='{DynamicResource BorderBrush}' BorderThickness='1' CornerRadius='4' Margin='0,0,0,12'>
            <ScrollViewer>
                <StackPanel Name='roleTaskPanel' Margin='10' Spacing='6'/>
            </ScrollViewer>
        </Border>
        <TextBlock Grid.Row='3' Text='Permissions of its own:' FontWeight='SemiBold' Margin='0,0,0,6'/>
        <Border Grid.Row='4' Name='rolePermissionBorder' BorderBrush='{DynamicResource BorderBrush}' BorderThickness='1' CornerRadius='4' Height='170' Background='Transparent'/>
        <TextBlock Grid.Row='5' Text='A right-click on the list adds, edits or removes a permission. It is given to the account the role is granted to.' TextWrapping='Wrap' FontSize='12' Margin='0,6,0,0' Foreground='{DynamicResource SecondaryTextBrush}'/>
        <TextBlock Grid.Row='6' Name='roleErrorTextBlock' TextWrapping='Wrap' Foreground='#C42B1C' Margin='0,8,0,0' IsVisible='False'/>
        <StackPanel Grid.Row='7' Orientation='Horizontal' HorizontalAlignment='Right' Spacing='8' Margin='0,12,0,0'>
            <Button Name='roleOkButton' Content='OK' MinWidth='96' HorizontalContentAlignment='Center' IsDefault='True'/>
            <Button Name='roleCancelButton' Content='Cancel' MinWidth='96' HorizontalContentAlignment='Center' IsCancel='True'/>
        </StackPanel>
    </Grid>
</Window>
"@
}

# The window of $Role of $Directory (a new role without it), not shown: its owner shows it.
# $OnSaved runs with $Context once the roles of the domain are written.
function New-OADUCDelegationRoleWindow {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [AllowNull()] [OADUCDelegationRole]$Role,
        [scriptblock]$OnSaved,
        [object]$Context
    )

    $xaml = Get-OADUCDelegationRoleWindowXaml
    $window = [Avalonia.Markup.Xaml.AvaloniaRuntimeXamlLoader]::Parse((ConvertTo-OADUCLocalizedXaml -Xaml $xaml))
    Set-OADUCWindowIcon -Window $window
    Register-OADUCThemeWindow -Window $window
    $ui = Get-OADUCAvaloniaNamedControl -Root $window -Xaml $xaml
    $window.Title = if ($Role) { Get-OADUCText 'Role: {0}' $Role.Name } else { Get-OADUCText 'New role' }
    $state = @{ Window = $window; Ui = $ui; Directory = $Directory; Original = $(if ($Role) { $Role.Name } else { '' }); OnSaved = $OnSaved; Context = $Context; Done = $false
        Tasks = [ordered]@{}; Permissions = [System.Collections.Generic.List[hashtable]]::new(); EntryWindow = $null; ActionWindow = $null }
    $window.Tag = $state

    # A role is delegated on the containers of the domain: the tasks of the DNS are not in it.
    foreach ($task in @(Get-OADUCDelegationTaskList | Where-Object Target -EQ 'Directory')) {
        $box = [Avalonia.Controls.CheckBox]::new()
        $box.Content = $task.Text
        $box.IsChecked = $Role -and @($Role.Tasks) -contains $task.Name
        $state.Tasks[$task.Name] = $box
        $ui.roleTaskPanel.Children.Add($box)
    }
    if ($Role) {
        $ui.roleNameTextBox.Text = $Role.Name
        $ui.roleDescriptionTextBox.Text = $Role.Description
        foreach ($permission in @($Role.Permissions)) {
            $copy = @{}
            foreach ($key in $permission.Keys) { $copy["$key"] = $permission[$key] }
            $state.Permissions.Add($copy)
        }
    }

    # The permissions of the role, and the menu of a right-click on them.
    $grid = [Avalonia.Controls.DataGrid]::new()
    $grid.IsReadOnly = $true
    $grid.SelectionMode = [Avalonia.Controls.DataGridSelectionMode]::Extended
    $grid.HeadersVisibility = [Avalonia.Controls.DataGridHeadersVisibility]::Column
    $grid.GridLinesVisibility = [Avalonia.Controls.DataGridGridLinesVisibility]::Horizontal
    foreach ($column in @(@('Type', 'Type', 0.5), @('Access', 'Access', 1.6), @('Applies to', 'AppliesTo', 1.4))) {
        $gridColumn = [Avalonia.Controls.DataGridTextColumn]::new()
        $gridColumn.Header = Get-OADUCText $column[0]
        $gridColumn.Binding = [Avalonia.Data.Binding]::new($column[1])
        $gridColumn.Width = [Avalonia.Controls.DataGridLength]::new($column[2], [Avalonia.Controls.DataGridLengthUnitType]::Star)
        $grid.Columns.Add($gridColumn)
    }
    $menu = [Avalonia.Controls.ContextMenu]::new()
    $menu.Tag = $state
    foreach ($entry in @(@('Add', 'Add...', 'add'), @('Edit', 'Edit...', 'edit'), @('Remove', 'Remove', 'delete'))) {
        $item = [Avalonia.Controls.MenuItem]::new()
        $item.Header = Get-OADUCText $entry[1]
        $data = Get-OADUCIconData -Name $entry[2]
        if ($data) { $icon = [Avalonia.Controls.PathIcon]::new(); $icon.Data = [Avalonia.Media.Geometry]::Parse($data); $item.Icon = $icon }
        $item.Tag = $state
        $state["$($entry[0])MenuItem"] = $item
        $null = $menu.Items.Add($item)
    }
    $state.AddMenuItem.Add_Click({ param($control) Show-OADUCRolePermissionEntry -State $control.Tag })
    $state.EditMenuItem.Add_Click({ param($control) Show-OADUCRolePermissionEntry -State $control.Tag -Edit })
    $state.RemoveMenuItem.Add_Click({ param($control) Remove-OADUCRolePermission -State $control.Tag })
    $menu.add_Opening({
            param($opening, $e)
            $selected = @($opening.Tag.Grid.SelectedItems | Where-Object { $_ -is [AvaloniaSecurityRow] }).Count
            $opening.Tag.EditMenuItem.IsVisible = $selected -eq 1
            $opening.Tag.RemoveMenuItem.IsVisible = $selected -gt 0
        })
    $grid.ContextMenu = $menu
    $ui.rolePermissionBorder.ContextMenu = $menu
    $ui.rolePermissionBorder.Child = $grid
    $state.Grid = $grid
    Update-OADUCRolePermission -State $state

    foreach ($control in 'roleOkButton', 'roleCancelButton') { $ui[$control].Tag = $state }
    $ui.roleOkButton.Add_Click({ param($control) Invoke-OADUCDelegationRoleOk -State $control.Tag })
    $ui.roleCancelButton.Add_Click({ param($control) $control.Tag.Window.Close() })
    $window
}

# A permission of a role as the window of an entry edits it: an entry for Everyone; $null when the
# forest cannot make it (a class or an attribute it has not).
function ConvertTo-OADUCRolePermissionAce {
    [CmdletBinding()]
    [OutputType([OADUCAce])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [hashtable]$Permission)

    $described = @{}
    foreach ($key in $Permission.Keys) { $described["$key"] = $Permission[$key] }
    $described.principal = 'S-1-1-0'
    try { ConvertTo-OADUCAce -Directory $Directory -Permission $described } catch { Write-Verbose "A permission of the role cannot be made: $($_.Exception.Message)"; $null }
}

# A permission of a role as a row: what it gives and what it applies to, as the Security page says
# them; as it is written when the forest cannot make it.
function ConvertTo-OADUCRolePermissionRow {
    [CmdletBinding()]
    [OutputType([AvaloniaSecurityRow])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [System.Collections.IDictionary]$Permission, [hashtable]$Names)

    if (-not $Names) { $Names = $Directory.GetSchemaGuids() }
    $described = @{}
    foreach ($key in $Permission.Keys) { $described["$key"] = $Permission[$key] }
    $ace = ConvertTo-OADUCRolePermissionAce -Directory $Directory -Permission $described
    [AvaloniaSecurityRow]@{
        Type = Get-OADUCText $(if ("$($Permission['type'])" -eq 'Deny') { 'Deny' } else { 'Allow' })
        Access = $(if ($ace) { Get-OADUCPermissionAccessText -Ace $ace -Names $Names } else { "$(@($Permission['rights']) -join ', ') $($Permission['objectType'])".Trim() })
        AppliesTo = $(if ($ace) { Get-OADUCPermissionScopeText -Ace $ace -Names $Names } else { "$($Permission['appliesTo']) $($Permission['inheritedObjectType'])".Trim() })
        Permission = $Permission
    }
}

# The permissions of the role, listed again.
function Update-OADUCRolePermission {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable]$State)

    $names = $State.Directory.GetSchemaGuids()
    $State.Grid.ItemsSource = [AvaloniaSecurityRow[]]@(foreach ($permission in $State.Permissions) { ConvertTo-OADUCRolePermissionRow -Directory $State.Directory -Permission $permission -Names $names })
}

# Add... or Edit...: the window of an entry without its account, owned by the window of the role;
# OK adds the permission (or replaces the one edited).
function Show-OADUCRolePermissionEntry {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable]$State, [switch]$Edit)

    $old = if ($Edit) { @($State.Grid.SelectedItems | Where-Object { $_ -is [AvaloniaSecurityRow] })[0].Permission }
    $ace = if ($old) { ConvertTo-OADUCRolePermissionAce -Directory $State.Directory -Permission $old }
    $name = if ("$($State.Ui.roleNameTextBox.Text)".Trim()) { "$($State.Ui.roleNameTextBox.Text)".Trim() } else { Get-OADUCText 'New role' }
    $entry = New-OADUCPermissionEntryWindow -Directory $State.Directory -Name $name -Ace $ace -WithoutPrincipal -Context @{ State = $State; Old = $old } -OnAccept {
        param($Ace, $Context)
        $permission = ConvertFrom-OADUCAce -Directory $Context.State.Directory -Ace $Ace
        $index = if ($Context.Old) { $Context.State.Permissions.IndexOf($Context.Old) } else { -1 }
        if ($index -ge 0) { $Context.State.Permissions[$index] = $permission } else { $Context.State.Permissions.Add($permission) }
        Update-OADUCRolePermission -State $Context.State
    }
    $State.EntryWindow = $entry
    $entry.Show($State.Window)
}

# Remove: the permissions selected, out of the role (written once OK is clicked).
function Remove-OADUCRolePermission {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'A list of a window.')]
    param([Parameter(Mandatory)] [hashtable]$State)

    foreach ($row in @($State.Grid.SelectedItems | Where-Object { $_ -is [AvaloniaSecurityRow] })) { $null = $State.Permissions.Remove($row.Permission) }
    Update-OADUCRolePermission -State $State
}

# OK: the role checked, then the roles of the domain written with it (in place of the one edited);
# closed once done, open with why not.
function Invoke-OADUCDelegationRoleOk {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable]$State)

    $ui = $State.Ui
    $ui.roleErrorTextBlock.IsVisible = $false
    $name = "$($ui.roleNameTextBox.Text)".Trim()
    $tasks = [string[]]@($State.Tasks.Keys | Where-Object { $State.Tasks[$_].IsChecked })
    $roles = @(Get-OADUCDelegationRoleList)
    $others = @($roles | Where-Object { -not [string]::Equals($_.Name, $State.Original, [System.StringComparison]::OrdinalIgnoreCase) })
    $problem = if (-not $name) { Get-OADUCText 'Type the name of the role.' }
    elseif (@($others | Where-Object { [string]::Equals($_.Name, $name, [System.StringComparison]::OrdinalIgnoreCase) }).Count) { Get-OADUCText "The role '{0}' is already defined." $name }
    elseif (-not $tasks.Count -and -not $State.Permissions.Count) { Get-OADUCText 'Check at least one task or add a permission.' }
    if ($problem) {
        $ui.roleErrorTextBlock.Text = $problem
        $ui.roleErrorTextBlock.IsVisible = $true
        return
    }
    $role = [OADUCDelegationRole]@{ Name = $name; Description = "$($ui.roleDescriptionTextBox.Text)".Trim(); Tasks = $tasks; Permissions = [object[]]@($State.Permissions) }
    # The role in its place, a new one last.
    $list = [System.Collections.Generic.List[OADUCDelegationRole]]::new()
    $placed = $false
    foreach ($each in $roles) {
        if ($State.Original -and [string]::Equals($each.Name, $State.Original, [System.StringComparison]::OrdinalIgnoreCase)) { $list.Add($role); $placed = $true } else { $list.Add($each) }
    }
    if (-not $placed) { $list.Add($role) }
    try {
        Save-OADUCDelegationRoleList -Directory $State.Directory -Role $list.ToArray()
        if ($State.OnSaved) { & $State.OnSaved $State.Context }
    } catch {
        $ui.roleErrorTextBlock.Text = $_.Exception.GetBaseException().Message
        $ui.roleErrorTextBlock.IsVisible = $true
        Write-OADUCLogEntry -Level Error -Source 'Users and Computers' -Message "The role $name cannot be saved." -ErrorRecord $_
        return
    }
    $State.Done = $true
    $State.Window.Close()
}
