<#
    Private implementation of Show-OADUCUsersAndComputers: the console of the users and computers,
    as Active Directory Users and Computers (dsa.msc). The tree of the domain on the left, the
    containers and objects of the selected container on the right, read when it is selected;
    the search of the objects of the container and below it; the properties of an object in a
    window of their own; Advanced Features shows those kept for the advanced view; Refresh (F5)
    reads the domain again; the actions on an account: Enable, Disable, Reset Password; New, Move,
    Delete, Rename in the menus of the tree and of the list.

    The views of the window are dot-sourced (Initialize-OADUCUsers*View): their functions and
    handlers live in the scope of this function, where each named control of the XAML is a
    variable of its name. Their state is in the hashtable $console: a handler that assigns a
    variable changes only its own copy of it.

    -OnShown exists for the GUI tests, as for the other windows: the scriptblock receives a
    hashtable of the named controls and of the state, runs inside the loop once the window is
    shown, and the window is then closed.
#>

function Start-OADUCUsersWindow {
    [CmdletBinding()]
    param(
        # The domain (Get-OADUCDirectory, Import-OADUCDirectory); $null when it could not be read.
        [AllowNull()] [OADUCDirectory]$Directory,

        # Why the domain could not be read.
        [string]$DirectoryError,

        # Parameters of Get-OADUCDirectory (Server, Credential, UseSsl): what Refresh reads again
        # when the domain could not be read.
        [hashtable]$DomainParameters = @{},

        # Language of the interface; English by default, so that the tests do not depend on the
        # language of the computer: Show-OADUCUsersAndComputers gives the one of the session.
        [string]$Language = 'en-US',

        [scriptblock]$OnShown
    )

    Initialize-OADUCAvaloniaRuntime
    $null = Set-OADUCLanguage -Language $Language
    if ($Directory) { Use-OADUCDomainConfiguration -Directory $Directory }

    $xaml = Get-OADUCUsersWindowXaml
    $window = [Avalonia.Markup.Xaml.AvaloniaRuntimeXamlLoader]::Parse((ConvertTo-OADUCLocalizedXaml -Xaml $xaml))
    Set-OADUCWindowIcon -Window $window
    # Each named control of the window in a variable of its name, where the views find it.
    $ui = Get-OADUCAvaloniaNamedControl -Root $window -Xaml $xaml
    foreach ($controlName in $ui.Keys) { Set-Variable -Name $controlName -Value $ui[$controlName] }
    $logoImage.Source = New-OADUCLogoBitmap

    # Directory: the domain shown; Tree: its root node; Container: the container listed; Reading:
    # the reading of its objects, posted; Mode: Container or Search (its search in Search, the
    # objects found at most in SearchLimit); SelectAfterRead: the DN of an object to select once
    # its container is listed; VersionItems: the version of OADUC, read once.
    $console = @{
        Directory = $Directory; DirectoryError = $DirectoryError; DomainParameters = $DomainParameters
        Advanced = $false; Tree = $null; Container = $null; Reading = $null; VersionItems = @(Get-OADUCVersionStatusItem)
        Mode = 'Container'; Search = $null; SearchLimit = 1000; SelectAfterRead = $null; StatusAfterRead = $null
        # The windows of the properties open, and those of the resultant password settings
        PropertyWindows = [System.Collections.Generic.List[object]]::new(); ResultantWindows = [System.Collections.Generic.List[object]]::new()
        # The window Reset Password open
        ResetPasswordWindow = $null
        # The window New Object open, and the container it makes the object in
        NewObjectWindow = $null; NewObjectContainer = $null
        # The window of Delete, Rename or Move open, and its object; the window Select Groups open
        ActionWindow = $null; ActionItem = $null; SelectWindow = $null
        # The window Delegation of Control open
        DelegationWindow = $null
        # What the containers delegate, by DN (Get-OADUCDelegationMarker), read once; Delegated OUs
        Delegation = $null; DelegatedOnly = $false
        # What I manage, kept for the next time; whether the configuration of the domain hides
        # what the account does not manage
        ManagedOnly = [bool](Get-OADUCUserSetting).ManagedOnly; ManagedImposed = $false
    }

    . Initialize-OADUCUsersTreeView
    . Initialize-OADUCUsersListView
    . Initialize-OADUCUsersSearchView
    . Initialize-OADUCUsersPropertiesView
    . Initialize-OADUCUsersAccountView
    . Initialize-OADUCUsersNewView
    . Initialize-OADUCUsersChangeView
    . Initialize-OADUCUsersToolbarView

    Update-ConsoleHeader
    Update-ConsoleTree -Select $(if ($Directory) { $Directory.Domain.DistinguishedName })
    Show-OADUCWindow -Window $window

    $onShownState = @{ Error = $null }
    if ($OnShown) {
        $controls = @{ Window = $window; Console = $console; OpenContainer = ${function:Open-ConsoleContainer}; Refresh = ${function:Invoke-ConsoleRefresh}; Search = ${function:Start-ConsoleSearch}; ShowProperties = ${function:Show-ConsolePropertySheet}
            SetAccountEnabled = ${function:Set-ConsoleAccountEnabled}; ShowResetPassword = ${function:Show-ConsoleResetPassword}
            UpdateAccountMenu = ${function:Update-ConsoleAccountMenu}; ShowNewObject = ${function:Show-ConsoleNewObject}
            UpdateObjectMenu = ${function:Update-ConsoleObjectMenu}; UpdateTreeMenu = ${function:Update-ConsoleTreeMenu}
            ShowDelete = ${function:Show-ConsoleDelete}; ShowRename = ${function:Show-ConsoleRename}; ShowMove = ${function:Show-ConsoleMove}
            ShowAddToGroup = ${function:Show-ConsoleAddToGroup}; ShowResultantPassword = ${function:Show-ConsoleResultantPassword}; ShowDelegation = ${function:Show-ConsoleDelegation}
            UpdateDelegation = ${function:Update-ConsoleDelegation} }
        foreach ($controlName in $ui.Keys) { $controls[$controlName] = $ui[$controlName] }
        [Avalonia.Threading.Dispatcher]::UIThread.Post([System.Action] {
                try { & $OnShown $controls } catch { $onShownState.Error = $_ } finally { $window.Close() }
            })
    }

    Invoke-OADUCWindowLoop -Window $window -KeepOpenOnError:(-not $OnShown)

    if ($onShownState.Error) { throw $onShownState.Error }
}
