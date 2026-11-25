<#
    New of the console of the users and computers (Start-OADUCUsersWindow), as the menu New of
    Active Directory Users and Computers: the button New of the header lists User, Group, Computer,
    Contact and Organizational unit, made in the container selected in the tree
    (New-OADUCNewObjectWindow). Once made, the tree and the container are read again, the object
    selected; the list says it under it. Nothing for a directory read only, nor for the results of
    a search (the container is the one of the tree).
#>

function Initialize-OADUCUsersNewView {
    # The window New Object of $Kind in the container listed.
    function Show-ConsoleNewObject {
        param([Parameter(Mandatory)] [ValidateSet('User', 'Group', 'Computer', 'Contact', 'OrganizationalUnit')] [string]$Kind)
        if (-not $console.Directory -or $console.Directory.IsReadOnly) { return }
        if ($console.Mode -ne 'Container' -or -not $console.Container) {
            $objectStatusTextBlock.Text = Get-OADUCText 'Select the container to create the object in, in the tree.'
            return
        }
        $objectStatusTextBlock.Text = ''
        # Not a closure: it runs from the loop of the console, where $console and the controls are.
        $onCreated = {
            param($Made)
            $container = $console.Container.DistinguishedName
            if ($Made -isnot [OADUCContainer]) { $console.SelectAfterRead = $Made.DistinguishedName }
            $console.StatusAfterRead = Get-OADUCText 'Object {0} has been created.' $Made.Name
            Update-ConsoleTree -Select $container
        }
        $new = New-OADUCNewObjectWindow -Directory $console.Directory -Kind $Kind -Container $console.Container.DistinguishedName -OnCreated $onCreated
        $console.NewObjectWindow = $new
        $new.add_Closed({ $console.NewObjectWindow = $null })
        $new.Show($window)
    }

    $newUserMenuItem.Add_Click({ Show-ConsoleNewObject -Kind User })
    $newGroupMenuItem.Add_Click({ Show-ConsoleNewObject -Kind Group })
    $newComputerMenuItem.Add_Click({ Show-ConsoleNewObject -Kind Computer })
    $newContactMenuItem.Add_Click({ Show-ConsoleNewObject -Kind Contact })
    $newUnitMenuItem.Add_Click({ Show-ConsoleNewObject -Kind OrganizationalUnit })
}
