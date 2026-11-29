<#
    The changes of the window of the properties of an object (New-OADUCPropertiesWindow), as the
    property sheet of Active Directory Users and Computers: the fields of the pages that say their
    attribute are text boxes, check boxes (the options of the account, a bit of userAccountControl,
    User must change password at next logon, Unlock account), a date (Account expires) or an object
    chosen (Manager, Managed By: Change..., Clear); Apply writes what changed in one change of the
    directory (the add-ons, the audit log), OK too then closes, Cancel forgets it. What the account may
    not write (allowedAttributesEffective of the domain controller) stays read only. The page
    Attributes, as the Attribute Editor: every attribute, its name and its values in words, those it
    has only by default; a double-click or Edit... opens the editor of its values
    (New-OADUCAttributeEditorWindow), written at once.
#>

# The attribute can be changed in the window: a directory that can be changed, an attribute the
# window changes, and one the account may write (allowedAttributesEffective; in memory, all).
function Test-OADUCPropertiesAttributeEditable {
    [CmdletBinding()]
    [OutputType([bool])]
    param([Parameter(Mandatory)] [hashtable]$State, [AllowEmptyString()] [string]$Attribute)

    if (-not $State.Editable -or -not $Attribute) { return $false }
    if (Test-OADUCAttributeChangeable -Name $Attribute) { return $false }
    if ($null -ne $State.Effective -and -not $State.Effective.Contains($Attribute)) { return $false }
    $true
}

# The control of a field that can be changed, added to the grid of its page at $Row (column 1): a
# text box (with its prefix), a date, an object chosen; its change kept in $State.Edits.
function Add-OADUCPropertiesFieldEditor {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [hashtable]$State,
        [Parameter(Mandatory)] $Grid,
        [Parameter(Mandatory)] [int]$Row,
        [Parameter(Mandatory)] [string]$Page,
        [Parameter(Mandatory)] [OADUCPropertyField]$Field
    )

    $edit = @{ Page = $Page; Label = $Field.Label; Attribute = $Field.Attribute; Kind = $Field.Kind; Original = $Field.Value; Raw = $Field.Raw; Pending = $Field.Raw; Control = $null; Name = $null }
    $holder = [Avalonia.Controls.Grid]::new()
    $holder.ColumnDefinitions = [Avalonia.Controls.ColumnDefinitions]::new('Auto,*,Auto,Auto')
    $holder.Margin = [Avalonia.Thickness]::new(0, 2, 0, 2)
    if ($Field.Kind -eq 'Reference') {
        $name = [Avalonia.Controls.TextBlock]::new()
        $name.Text = $Field.Value
        $name.VerticalAlignment = [Avalonia.Layout.VerticalAlignment]::Center
        $name.TextTrimming = [Avalonia.Media.TextTrimming]::CharacterEllipsis
        [Avalonia.Controls.Grid]::SetColumn($name, 1)
        $holder.Children.Add($name)
        $edit.Name = $name
        foreach ($action in 'Change', 'Clear') {
            $button = [Avalonia.Controls.Button]::new()
            $button.Content = Get-OADUCText $(if ($action -eq 'Change') { 'Change...' } else { 'Clear' })
            $button.Margin = [Avalonia.Thickness]::new(8, 0, 0, 0)
            $button.Tag = @{ State = $State; Edit = $edit }
            if ($action -eq 'Change') { $button.Add_Click({ param($control) Show-OADUCPropertiesReference -State $control.Tag.State -Edit $control.Tag.Edit }) }
            else { $button.Add_Click({ param($control) $control.Tag.Edit.Pending = ''; $control.Tag.Edit.Name.Text = ''; Update-OADUCPropertiesDirty -State $control.Tag.State }) }
            [Avalonia.Controls.Grid]::SetColumn($button, $(if ($action -eq 'Change') { 2 } else { 3 }))
            $holder.Children.Add($button)
        }
    } else {
        if ($Field.Prefix) {
            $prefix = [Avalonia.Controls.TextBlock]::new()
            $prefix.Text = $Field.Prefix
            $prefix.VerticalAlignment = [Avalonia.Layout.VerticalAlignment]::Center
            $prefix.Margin = [Avalonia.Thickness]::new(0, 0, 4, 0)
            $holder.Children.Add($prefix)
        }
        $box = [Avalonia.Controls.TextBox]::new()
        $box.Text = $Field.Value
        if ($Field.Kind -eq 'Expires') { $box.Watermark = Get-OADUCText 'Never, or a date: 2026-12-31' }
        $box.Tag = $State
        $box.add_PropertyChanged({
                param($control, $e)
                if ($e.Property -eq [Avalonia.Controls.TextBox]::TextProperty) { Update-OADUCPropertiesDirty -State $control.Tag }
            })
        [Avalonia.Controls.Grid]::SetColumn($box, 1)
        [Avalonia.Controls.Grid]::SetColumnSpan($box, 3)
        $holder.Children.Add($box)
        $edit.Control = $box
    }
    [Avalonia.Controls.Grid]::SetRow($holder, $Row)
    [Avalonia.Controls.Grid]::SetColumn($holder, 1)
    $Grid.Children.Add($holder)
    $State.Edits.Add($edit)
}

# An option of the account that can be changed: its check box kept in $State.Edits.
function Add-OADUCPropertiesFlagEditor {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable]$State, [Parameter(Mandatory)] [string]$Page, [Parameter(Mandatory)] [OADUCPropertyField]$Field, [Parameter(Mandatory)] $Box)

    $Box.IsHitTestVisible = $true
    $Box.Focusable = $true
    $Box.Tag = $State
    $Box.add_IsCheckedChanged({ param($control) Update-OADUCPropertiesDirty -State $control.Tag })
    $State.Edits.Add(@{ Page = $Page; Label = $Field.Label; Attribute = $Field.Attribute; Kind = $Field.Kind; Bit = $Field.Bit; Original = [bool]$Field.Checked; Control = $Box })
}

# The changes the fields of the pages make, as the attributes they write: @{ attribute = values }.
function Get-OADUCPropertiesChange {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [hashtable]$State)

    $replace = @{}
    $control = [long]0
    $attributes = $State.Sheet.Attributes
    if ($attributes.ContainsKey('userAccountControl')) { $control = [long]"$($attributes['userAccountControl'][0])" }
    $newControl = $control
    foreach ($edit in $State.Edits) {
        switch ($edit.Kind) {
            'Text' {
                $typed = "$($edit.Control.Text)".Trim()
                if ($typed -ne "$($edit.Original)".Trim()) { $replace[$edit.Attribute] = [string[]]@($typed | Where-Object { $_ }) }
            }
            'Expires' {
                $typed = "$($edit.Control.Text)".Trim()
                if ($typed -eq "$($edit.Original)".Trim()) { continue }
                if (-not $typed -or $typed -eq (Get-OADUCText 'Never') -or $typed -eq 'Never') { $replace['accountExpires'] = [string[]]@('0'); continue }
                $date = [datetime]::MinValue
                if (-not ([datetime]::TryParse($typed, [cultureinfo]::CurrentCulture, [System.Globalization.DateTimeStyles]::AssumeLocal, [ref]$date) -or
                        [datetime]::TryParse($typed, [cultureinfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::AssumeLocal, [ref]$date))) {
                    throw (Get-OADUCText 'Account expires: Never, or a date (2026-12-31), not {0}.' $typed)
                }
                $replace['accountExpires'] = [string[]]@("$($date.ToUniversalTime().ToFileTimeUtc())")
            }
            'Reference' { if ("$($edit.Pending)" -ne "$($edit.Raw)") { $replace[$edit.Attribute] = [string[]]@($edit.Pending | Where-Object { $_ }) } }
            'Flag' {
                $checked = [bool]$edit.Control.IsChecked
                if ($checked) { $newControl = $newControl -bor $edit.Bit } else { $newControl = $newControl -band (-bnot $edit.Bit) }
            }
            'MustChange' { if ([bool]$edit.Control.IsChecked -ne $edit.Original) { $replace['pwdLastSet'] = [string[]]@($(if ($edit.Control.IsChecked) { '0' } else { '-1' })) } }
            'Unlock' { if ($edit.Original -and -not $edit.Control.IsChecked) { $replace['lockoutTime'] = [string[]]@('0') } }
        }
    }
    if ($newControl -ne $control) { $replace['userAccountControl'] = [string[]]@("$newControl") }
    $replace
}

# Apply enabled once a field changed.
function Update-OADUCPropertiesDirty {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable]$State)

    if (-not $State.Ui.propertiesApplyButton) { return }
    $changed = try { (Get-OADUCPropertiesChange -State $State).Count -gt 0 } catch { $true }
    $State.Ui.propertiesApplyButton.IsEnabled = $changed
}

# Apply: what the fields changed written in one change of the directory, then the pages read
# again; $false when it is refused (said under the pages).
function Invoke-OADUCPropertiesApply {
    [CmdletBinding()]
    [OutputType([bool])]
    param([Parameter(Mandatory)] [hashtable]$State)

    Set-OADUCPropertiesError -State $State -Text ''
    try {
        $replace = Get-OADUCPropertiesChange -State $State
        if (-not $replace.Count) { return $true }
        $directory = $State.Directory
        $directory.SetAttributes($directory.FindObject($State.DistinguishedName), $replace, @{}, @{})
    } catch {
        Set-OADUCPropertiesError -State $State -Text (Get-OADUCText 'The changes of {0} are not saved: {1}' $State.Name $_.Exception.GetBaseException().Message)
        Write-OADUCLogEntry -Level Error -Source 'Users and Computers' -Message "The changes of $($State.DistinguishedName) are not saved." -ErrorRecord $_
        return $false
    }
    Update-OADUCPropertiesValue -State $State
    $true
}

# The values of the pages read again from the directory: the fields not being changed, the page
# Attributes, Apply.
function Update-OADUCPropertiesValue {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable]$State)

    $sheet = New-OADUCPropertySheet -Directory $State.Directory -DistinguishedName $State.DistinguishedName
    $State.Sheet = $sheet
    foreach ($edit in $State.Edits) {
        $page = $sheet.GetPage($edit.Page)
        $field = if ($page) { @($page.Fields | Where-Object Label -EQ $edit.Label)[0] }
        if (-not $field) { continue }
        switch ($edit.Kind) {
            { $_ -in 'Text', 'Expires' } { $edit.Original = $field.Value; $edit.Control.Text = $field.Value; if ($edit.Kind -eq 'Expires') { $edit.Raw = $field.Raw } }
            'Reference' { $edit.Raw = $field.Raw; $edit.Pending = $field.Raw; $edit.Name.Text = $field.Value }
            default { $edit.Original = [bool]$field.Checked; $edit.Control.IsChecked = [bool]$field.Checked }
        }
    }
    if ($State.AttributePanel) { Update-OADUCPropertiesAttributeList -State $State }
    Update-OADUCPropertiesDirty -State $State
}

# Change... of Manager or Managed By: the window Select, one user or contact (a group too for Managed
# By), kept until Apply.
function Show-OADUCPropertiesReference {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable]$State, [Parameter(Mandatory)] [hashtable]$Edit)

    Set-OADUCPropertiesError -State $State -Text ''
    $types = if ($Edit.Attribute -eq 'managedBy') { 'User', 'Group', 'Contact' } else { 'User', 'Contact' }
    $select = New-OADUCSelectObjectWindow -Directory $State.Directory -Type $types -Title (Get-OADUCText 'Select User or Contact') `
        -Message (Get-OADUCText '{0} of {1}:' (Get-OADUCText $Edit.Label) $State.Name) -Context @{ State = $State; Edit = $Edit } -OnAccept {
            param($Chosen, $Context)
            $first = @($Chosen)[0]
            if (-not $first) { return }
            $Context.Edit.Pending = $first.DistinguishedName
            $Context.Edit.Name.Text = $first.Name
            Update-OADUCPropertiesDirty -State $Context.State
        }
    $State.SelectWindow = $select
    $select.Show($State.Window)
}

# The page Attributes, as the Attribute Editor: Show only attributes that have values, a filter,
# the list (Attribute, Value), Edit...; its state in $State.AttributePanel.
function Add-OADUCPropertiesAttributePanel {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable]$State, [Parameter(Mandatory)] $Panel)

    $top = [Avalonia.Controls.Grid]::new()
    $top.ColumnDefinitions = [Avalonia.Controls.ColumnDefinitions]::new('*,Auto,Auto')
    $filter = [Avalonia.Controls.TextBox]::new()
    $filter.Watermark = Get-OADUCText 'Filter the attributes'
    $filter.Tag = $State
    $filter.add_PropertyChanged({ param($control, $e) if ($e.Property -eq [Avalonia.Controls.TextBox]::TextProperty) { Update-OADUCPropertiesAttributeList -State $control.Tag } })
    $top.Children.Add($filter)
    $only = [Avalonia.Controls.CheckBox]::new()
    $only.Content = Get-OADUCText 'Show only attributes that have values'
    $only.IsChecked = $true
    $only.Margin = [Avalonia.Thickness]::new(12, 0, 0, 0)
    $only.Tag = $State
    $only.add_IsCheckedChanged({ param($control) Update-OADUCPropertiesAttributeList -State $control.Tag })
    [Avalonia.Controls.Grid]::SetColumn($only, 1)
    $top.Children.Add($only)
    $Panel.Children.Add($top)

    $grid = [Avalonia.Controls.DataGrid]::new()
    $grid.IsReadOnly = $true
    $grid.SelectionMode = [Avalonia.Controls.DataGridSelectionMode]::Single
    $grid.HeadersVisibility = [Avalonia.Controls.DataGridHeadersVisibility]::Column
    $grid.GridLinesVisibility = [Avalonia.Controls.DataGridGridLinesVisibility]::Horizontal
    $grid.MinHeight = 200
    $grid.Margin = [Avalonia.Thickness]::new(0, 10, 0, 0)
    # In the rows of the page (a grid): the list below the filter, as high as the page.
    [Avalonia.Controls.Grid]::SetRow($grid, 1)
    foreach ($column in @(@('Attribute', 'Name', 1.0), @('Value', 'Value', 2.0))) {
        $gridColumn = [Avalonia.Controls.DataGridTextColumn]::new()
        $gridColumn.Header = Get-OADUCText $column[0]
        $gridColumn.Binding = [Avalonia.Data.Binding]::new($column[1])
        $gridColumn.Width = [Avalonia.Controls.DataGridLength]::new($column[2], [Avalonia.Controls.DataGridLengthUnitType]::Star)
        $grid.Columns.Add($gridColumn)
    }
    $grid.Tag = $State
    $grid.add_DoubleTapped({ param($control) Show-OADUCPropertiesAttributeEditor -State $control.Tag })
    $Panel.Children.Add($grid)
    $edit = [Avalonia.Controls.Button]::new()
    $edit.Content = Get-OADUCText 'Edit...'
    $edit.MinWidth = 96
    $edit.Tag = $State
    $edit.IsVisible = [bool]$State.Editable
    $edit.Add_Click({ param($control) Show-OADUCPropertiesAttributeEditor -State $control.Tag })
    # Beside the filter: below the list, it would scroll out of the page.
    $edit.Margin = [Avalonia.Thickness]::new(12, 0, 0, 0)
    [Avalonia.Controls.Grid]::SetColumn($edit, 2)
    $top.Children.Add($edit)
    $State.AttributePanel = @{ Filter = $filter; Only = $only; Grid = $grid; Edit = $edit }
    Update-OADUCPropertiesAttributeList -State $State
}

# The rows of the page Attributes: the attributes of the object (those it may have too unless Show
# only attributes that have values), filtered by the text typed.
function Update-OADUCPropertiesAttributeList {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable]$State)

    $panel = $State.AttributePanel
    $attributes = $State.Sheet.Attributes
    $names = Get-OADUCAttributeNameMap -Attributes $attributes
    $all = [System.Collections.Generic.SortedSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($name in $attributes.Keys) { if ($name -notin 'allowedAttributes', 'allowedAttributesEffective') { $null = $all.Add($(if ($names.ContainsKey($name)) { $names[$name] } else { $name })) } }
    if (-not $panel.Only.IsChecked) {
        # Those it may have: the schema of the domain controller says them; in memory, those the pages show.
        if ($attributes.ContainsKey('allowedAttributes')) { foreach ($name in $attributes['allowedAttributes']) { $null = $all.Add("$name") } }
        else { foreach ($page in $State.Sheet.Pages) { foreach ($field in $page.Fields) { if ($field.Attribute -and $page.Name -ne 'Attributes') { $null = $all.Add($field.Attribute) } } } }
    }
    $typed = "$($panel.Filter.Text)".Trim()
    $notSet = Get-OADUCText '<not set>'
    $panel.Grid.ItemsSource = [AvaloniaAttributeRow[]]@(foreach ($name in $all) {
            if ($typed -and $name -notlike "*$typed*") { continue }
            $set = $attributes.ContainsKey($name)
            [AvaloniaAttributeRow]@{ Name = $name; IsSet = $set; Value = $(if ($set) { @($attributes[$name] | ForEach-Object { Format-OADUCAttributeValue -Name $name -Value "$_" }) -join '; ' } else { $notSet }) }
        })
}

# Edit... of the page Attributes: the editor of the values of the attribute selected, written at
# once; why it cannot be changed, said under the pages.
function Show-OADUCPropertiesAttributeEditor {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable]$State)

    Set-OADUCPropertiesError -State $State -Text ''
    $row = $State.AttributePanel.Grid.SelectedItem
    if ($row -isnot [AvaloniaAttributeRow]) { return }
    if (-not $State.Editable) { return }
    $why = Test-OADUCAttributeChangeable -Name $row.Name
    if (-not $why -and $null -ne $State.Effective -and -not $State.Effective.Contains($row.Name)) { $why = Get-OADUCText 'The account may not change {0}.' $row.Name }
    if (-not $why) {
        try {
            $schema = Get-OADUCAttributeSchema -Directory $State.Directory -Name $row.Name
            if (Test-OADUCBinaryAttributeSyntax -Schema $schema) { $why = Get-OADUCText '{0} holds bytes: it is not changed here.' $row.Name }
        } catch { $why = $_.Exception.GetBaseException().Message }
    }
    if ($why) { Set-OADUCPropertiesError -State $State -Text $why; return }
    $values = [string[]]@(if ($State.Sheet.Attributes.ContainsKey($row.Name)) { $State.Sheet.Attributes[$row.Name] | ForEach-Object { "$_" } })
    $editor = New-OADUCAttributeEditorWindow -Schema $schema -Value $values -Context @{ State = $State; Name = $row.Name } -OnAccept {
        param($Values, $Context)
        $directory = $Context.State.Directory
        $directory.SetAttributes($directory.FindObject($Context.State.DistinguishedName), @{ $Context.Name = [string[]]@($Values) }, @{}, @{})
        Update-OADUCPropertiesValue -State $Context.State
    }
    $State.EditorWindow = $editor
    $editor.Show($State.Window)
}
