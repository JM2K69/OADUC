<#
    The properties of the objects of the console of the users and computers
    (Start-OADUCUsersWindow): a double-click on an object, or Properties in the menu of the list,
    opens the window of its properties (New-OADUCPropertySheet, New-OADUCPropertiesWindow), owned by
    the console; Open the folder opens the container of an object found by a search, the object
    selected. The properties are read when they are asked for, the page of every attribute in the
    advanced view.
#>

function Initialize-OADUCUsersPropertiesView {
    # The window of the properties of the object of $Row, beside the console; why it cannot be read
    # under the list.
    function Show-ConsolePropertySheet {
        param([Parameter(Mandatory)] [AvaloniaObjectRow]$Row)
        try {
            $sheet = New-OADUCPropertySheet -Directory $console.Directory -DistinguishedName $Row.Item.DistinguishedName -Advanced:$console.Advanced
        } catch {
            $objectStatusTextBlock.Text = Get-OADUCText 'The properties of {0} cannot be read: {1}' $Row.Name $_.Exception.GetBaseException().Message
            Write-OADUCLogEntry -Level Error -Source 'Users and Computers' -Message "The properties of $($Row.Item.DistinguishedName) cannot be read." -ErrorRecord $_
            return
        }
        $properties = New-OADUCPropertiesWindow -Sheet $sheet -Type $Row.Type -IconData $Row.IconData -IconBrush $Row.IconBrush -Directory $console.Directory
        $console.PropertyWindows.Add($properties)
        # Not a closure: a handler that runs once this function has returned finds $console in
        # the scope of the window.
        $properties.add_Closed({ param($closed) $null = $console.PropertyWindows.Remove($closed) })
        $properties.Show($window)
    }

    # The container of an object found by a search, opened, the object selected once listed.
    function Open-ConsoleFolder {
        param([Parameter(Mandatory)] [AvaloniaObjectRow]$Row)
        $console.SelectAfterRead = $Row.Item.DistinguishedName
        Open-ConsoleContainer -DistinguishedName $Row.Item.GetParentDistinguishedName()
    }

    $objectPropertiesMenuItem.Add_Click({
            if ($objectGrid.SelectedItem -is [AvaloniaObjectRow]) { Show-ConsolePropertySheet -Row $objectGrid.SelectedItem }
        })
    $objectOpenFolderMenuItem.Add_Click({
            if ($objectGrid.SelectedItem -is [AvaloniaObjectRow]) { Open-ConsoleFolder -Row $objectGrid.SelectedItem }
        })
    # Properties for a row of the list; Open the folder for an object found by a search (the menu
    # of the list is set when it opens: the changes view).
    function Update-ConsolePropertiesMenu {
        $row = $objectGrid.SelectedItem -is [AvaloniaObjectRow]
        $objectPropertiesMenuItem.IsVisible = $row
        $objectOpenFolderMenuItem.IsVisible = $row -and $console.Mode -eq 'Search'
    }
}
