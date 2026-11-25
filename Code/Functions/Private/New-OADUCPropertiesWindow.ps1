<#
    The window of the properties of an object (the console of the users and computers), as the
    property sheet of Active Directory Users and Computers: its name and type, a page for each tab
    of its properties (New-OADUCPropertySheet), read only. The pages are listed on the left, not as
    tabs above: an account has eight or nine, wider in French, which would wrap on several rows. The fields of a page: a label and its
    value, which can be selected and copied; an option of an account: a check box; the objects a
    page lists (Members, Member Of, the direct reports): their name and folder, the primary group
    said under them. Opened beside the console, owned by it: it closes with it.
#>

function Get-OADUCPropertiesWindowXaml {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    @"
<Window xmlns='https://github.com/avaloniaui'
        xmlns:x='http://schemas.microsoft.com/winfx/2006/xaml'
        Title='Properties'
        Width='820' Height='620'
        MinWidth='600' MinHeight='420'
        WindowStartupLocation='CenterOwner'
        Background='{DynamicResource BackgroundBrush}'
        Name='PropertiesWindow'>

$(Get-OADUCWindowResourceXaml)

    <Grid RowDefinitions='Auto,*,Auto' Margin='16'>
        <!-- The object: its icon, its name and its type -->
        <Grid Grid.Row='0' ColumnDefinitions='Auto,*' Margin='0,0,0,12'>
            <PathIcon Grid.Column='0' Name='propertiesIcon' Width='32' Height='32' Margin='0,0,12,0' VerticalAlignment='Center'/>
            <StackPanel Grid.Column='1' VerticalAlignment='Center'>
                <SelectableTextBlock Name='propertiesNameTextBlock' FontSize='18' FontWeight='SemiBold' TextWrapping='Wrap' Foreground='{DynamicResource TextBrush}'/>
                <TextBlock Name='propertiesTypeTextBlock' FontSize='12' Foreground='{DynamicResource SecondaryTextBrush}'/>
            </StackPanel>
        </Grid>
        <!-- The pages on the left, their content on the right -->
        <TabControl Grid.Row='1' Name='propertyTabs' TabStripPlacement='Left'/>
        <Button Grid.Row='2' Name='propertiesCloseButton' Content='Close' HorizontalAlignment='Right' MinWidth='96'
                HorizontalContentAlignment='Center' Margin='0,12,0,0'/>
    </Grid>
</Window>
"@
}

# The window of the properties of $Sheet, its tabs built, not shown: the console shows it owned by
# its window. $Type, $IconData and $IconBrush: those of the row of the object in the list.
function New-OADUCPropertiesWindow {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [OADUCPropertySheet]$Sheet,
        [string]$Type,
        [string]$IconData,
        [string]$IconBrush
    )

    $xaml = Get-OADUCPropertiesWindowXaml
    $properties = [Avalonia.Markup.Xaml.AvaloniaRuntimeXamlLoader]::Parse((ConvertTo-OADUCLocalizedXaml -Xaml $xaml))
    Set-OADUCWindowIcon -Window $properties
    Register-OADUCThemeWindow -Window $properties
    $ui = Get-OADUCAvaloniaNamedControl -Root $properties -Xaml $xaml
    $properties.Title = Get-OADUCText 'Properties of {0}' $Sheet.Name
    $ui.propertiesNameTextBlock.Text = $Sheet.Name
    $ui.propertiesTypeTextBlock.Text = $Type
    if ($IconData) { $ui.propertiesIcon.Data = [Avalonia.Media.Geometry]::Parse($IconData) }
    if ($IconBrush) { $ui.propertiesIcon.Foreground = [Avalonia.Media.Brush]::Parse($IconBrush) }
    $ui.propertiesCloseButton.Add_Click({ $properties.Close() }.GetNewClosure())
    $properties.add_KeyDown({
            param($control, $e)
            if ($e.Key -eq [Avalonia.Input.Key]::Escape) { $control.Close(); $e.Handled = $true }
        })

    $secondary = [Avalonia.Controls.ResourceNodeExtensions]::GetResourceObservable($properties, 'SecondaryTextBrush', $null)
    foreach ($page in $Sheet.Pages) {
        $panel = [Avalonia.Controls.StackPanel]::new()
        $panel.Spacing = 10
        $panel.Margin = [Avalonia.Thickness]::new(4, 12, 4, 4)
        # The fields: a label and its value, the options as check boxes.
        if ($page.Fields.Count) {
            $grid = [Avalonia.Controls.Grid]::new()
            $grid.ColumnDefinitions = [Avalonia.Controls.ColumnDefinitions]::new('Auto,*')
            $row = 0
            foreach ($field in $page.Fields) {
                $grid.RowDefinitions.Add([Avalonia.Controls.RowDefinition]::new([Avalonia.Controls.GridLength]::Auto))
                # The page of every attribute shows their names as they are.
                $label = if ($page.Name -eq 'Attributes') { $field.Label } else { Get-OADUCText $field.Label }
                if ($field.IsFlag) {
                    $box = [Avalonia.Controls.CheckBox]::new()
                    $box.Content = $label
                    $box.IsChecked = $field.Checked
                    $box.IsHitTestVisible = $false
                    $box.Focusable = $false
                    [Avalonia.Controls.Grid]::SetColumnSpan($box, 2)
                    [Avalonia.Controls.Grid]::SetRow($box, $row)
                    $grid.Children.Add($box)
                } else {
                    $name = [Avalonia.Controls.TextBlock]::new()
                    $name.Text = Get-OADUCText '{0}:' $label
                    # A long label on two lines, not the values: User logon name (pre-Windows 2000)
                    # is wider than half the page in French.
                    $name.TextWrapping = [Avalonia.Media.TextWrapping]::Wrap
                    $name.MaxWidth = 260
                    $name.Margin = [Avalonia.Thickness]::new(0, 4, 16, 4)
                    $null = $name.Bind([Avalonia.Controls.TextBlock]::ForegroundProperty, $secondary)
                    [Avalonia.Controls.Grid]::SetRow($name, $row)
                    $grid.Children.Add($name)
                    $value = [Avalonia.Controls.SelectableTextBlock]::new()
                    $value.Text = $field.Value
                    $value.TextWrapping = [Avalonia.Media.TextWrapping]::Wrap
                    $value.Margin = [Avalonia.Thickness]::new(0, 4, 0, 4)
                    [Avalonia.Controls.Grid]::SetRow($value, $row)
                    [Avalonia.Controls.Grid]::SetColumn($value, 1)
                    $grid.Children.Add($value)
                }
                $row++
            }
            $panel.Children.Add($grid)
        }
        # The objects the page lists: their name and folder.
        if ($page.IsList -or $page.Items.Count) {
            if ($page.Fields.Count) {
                $title = [Avalonia.Controls.TextBlock]::new()
                $title.Text = Get-OADUCText 'Direct reports'
                $title.FontWeight = [Avalonia.Media.FontWeight]::SemiBold
                $panel.Children.Add($title)
            }
            $list = [Avalonia.Controls.DataGrid]::new()
            $list.IsReadOnly = $true
            $list.HeadersVisibility = [Avalonia.Controls.DataGridHeadersVisibility]::Column
            $list.GridLinesVisibility = [Avalonia.Controls.DataGridGridLinesVisibility]::Horizontal
            $list.MinHeight = 120
            $list.MaxHeight = 380
            foreach ($column in @(@('Name', 'Name', 1.0), @('Folder', 'Folder', 1.5))) {
                $gridColumn = [Avalonia.Controls.DataGridTextColumn]::new()
                $gridColumn.Header = Get-OADUCText $column[0]
                $gridColumn.Binding = [Avalonia.Data.Binding]::new($column[1])
                $gridColumn.Width = [Avalonia.Controls.DataGridLength]::new($column[2], [Avalonia.Controls.DataGridLengthUnitType]::Star)
                $list.Columns.Add($gridColumn)
            }
            $list.ItemsSource = [object[]]@($page.Items)
            $panel.Children.Add($list)
            $primary = @($page.Items | Where-Object IsPrimary)
            if ($primary.Count) {
                $note = [Avalonia.Controls.TextBlock]::new()
                $note.Text = Get-OADUCText 'Primary group: {0}' $primary[0].Name
                $null = $note.Bind([Avalonia.Controls.TextBlock]::ForegroundProperty, $secondary)
                $panel.Children.Add($note)
            }
            if (-not $page.Items.Count) {
                $none = [Avalonia.Controls.TextBlock]::new()
                $none.Text = Get-OADUCText 'None'
                $null = $none.Bind([Avalonia.Controls.TextBlock]::ForegroundProperty, $secondary)
                $panel.Children.Add($none)
            }
        }
        $scroll = [Avalonia.Controls.ScrollViewer]::new()
        $scroll.Content = $panel
        $tab = [Avalonia.Controls.TabItem]::new()
        $tab.Header = Get-OADUCText $page.Name
        # The size of a text of the window: a tab of Fluent is written large.
        $tab.FontSize = 14
        $tab.MinHeight = 34
        $tab.Padding = [Avalonia.Thickness]::new(12, 6, 16, 6)
        $tab.Content = $scroll
        # The page it shows, for the tests.
        $tab.Tag = $page
        $null = $ui.propertyTabs.Items.Add($tab)
    }
    $ui.propertyTabs.SelectedIndex = 0
    $properties
}
