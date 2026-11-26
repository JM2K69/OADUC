# The user interface

## Avalonia from PowerShell

The windows are [Avalonia 11](https://avaloniaui.net/), hosted by PowerShell 7.4:

- the **XAML** of each window is a string a function of the module builds
  (`Get-OADUCLauncherWindowXaml`, `Get-OADUCAuditLogWindowXaml`), parsed at runtime
  (`AvaloniaRuntimeXamlLoader.Parse`): no compiled assembly in the module. Each one takes
  `Get-OADUCWindowResourceXaml`: the styles, the icons and the brushes of both themes, the same in
  every window. What depends on the data (the tiles of the launcher) is built in code;
- the application is set up once per process (`SetupWithoutStarting`, the Fluent theme and the one
  of the `DataGrid`); a module imported again reuses it. On Linux, `DISPLAY` is `:0` when the
  process has none;
- the data of the lists are small PowerShell classes (`AvaloniaAuditRow`, `AvaloniaStatusItem`,
  `AvaloniaTreeNode`), not `PSCustomObject`: Avalonia binds to their properties.

## The runtime

`Resources/AvaloniaPackages.json` pins the 21 NuGet packages of the windows (Avalonia, Skia,
HarfBuzz, their native libraries per runtime) with their SHA-512, and each file of the runtime of
each platform with its SHA-256 ([file formats](file-formats.md#avaloniapackagesjson)). On the first
opening of a window, the console downloads the packages of the runtime of the computer from
nuget.org, checks each one before extracting anything, checks each file, stages them, and moves
them into place at once: `Avalonia/bin/<rid>` of the module when it can be written to, else
`OADUC/Avalonia/<version>/<rid>` in the data folder of the user. Each time it is loaded, the
runtime is checked again: its files pinned, and no other library next to them.

`OADUC_NUGET_SOURCE` gives another source (a NuGet feed, or a folder of `.nupkg` files);
`OADUC_AVALONIA_NO_DOWNLOAD=1` forbids the download. `OADUC/Avalonia/Get-AvaloniaBinaries.ps1`
installs the runtime beforehand, or for another platform.

## The texts of the windows

The texts are written in English in the code and the XAML. `ConvertTo-OADUCLocalizedXaml`
translates the XAML of a window before it is parsed: the values of its `Header`, `Text`,
`Content`, `Watermark`, `PlaceholderText`, `ToolTip.Tip` and `Title` attributes, not the bindings
(`{...}`). The texts the code sets go through `Get-OADUCText`. Both read
`Resources/Strings/<culture>.psd1` ([file formats](file-formats.md#the-texts-of-the-interface)).

A window is in the language it is given (`-Language`), by default the one of the session. The
launcher changes its language in its list: its texts and its tiles at once, the consoles opened
after it, and the next start. The commands, their messages and their errors stay in English.

## The theme

The windows start on the theme of the system. The **Dark mode** / **Light mode** button of any
window (the launcher, the audit log) changes every window open, the text and the icon of their
button too; a window opened later starts on it. The choice is kept in the settings of the user
(`Theme`): the consoles the launcher starts, each in its process, start on it, and while a process
has a window, it looks at the settings once a second, so that its windows follow a theme chosen in
another process.

The brushes of both themes (`PrimaryBrush`, `BackgroundBrush`, `TextBrush`...) are in
`Get-OADUCWindowResourceXaml`; the windows use them as `{DynamicResource ...}`.

## Icons

[Fluent UI System Icons](https://github.com/microsoft/fluentui-system-icons) (MIT), size 20,
regular, in `Resources/Icons`: the window reads the paths of each SVG as an Avalonia geometry,
available in XAML as `{StaticResource Icon.<name>}`, and in code with `Get-OADUCIconData`. Adding
an icon is adding its SVG there. Emoji were used before, but most Linux desktops have no font to
draw them.

## The logo

`Resources/oaduc.png` (256 x 256, transparent) is the icon of every window (title bar, task bar)
and the image of their header, shown in 44 x 44. An add-on can give others: its hook `WindowLogo`
is asked once per kind, `Icon` or `Header`, and gives the path of an image
([add-ons](add-ons.md)). A path that is not a file, or a hook that fails, keeps the logo of OADUC,
said in the technical log. A logo that cannot be read leaves the window without it: it is never a
reason not to open it.

## Without a window

The items of the status bar of the consoles are built by `Get-OADUCStatusBarItem` without any
Avalonia type: this computer (its name, its system, its role when it is a domain controller), its
addresses, its domain, the domain controller the directory was read from and the account, and the
version of OADUC with a dot (green: the latest of the PowerShell Gallery; orange: a newer one, its
command in the tooltip; grey: the Gallery was not read). They are tested without a UI.

## The code of a window

The named controls of a window (`Name='...'` in its XAML) are in one table, `$ui`, by their name:
the launcher reads them from its XAML in one loop (`Get-OADUCAvaloniaNamedControl`), the audit log
window from the list of its names (`Get-OADUCAvaloniaControl`). The functions of a window are
defined inside it, and its state, its functions and its handlers live in the scope of the window
while it is open.

!!! note "Closures"
    A handler made with `GetNewClosure()` runs in a new dynamic module: it no longer sees the
    private functions of the module. OADUC keeps closures for data (the token of a loop, the entry
    of a window of the theme); a handler that calls the module is not a closure.

## The console of the users and computers { #the-console-of-the-users-and-computers }

`Start-OADUCUsersWindow`, behind `Show-OADUCUsersAndComputers`, is too large for one function: its
views are dot-sourced into it (`Initialize-OADUCUsers*View.ps1`: the header and the status bar, the
tree, the list, the search, the properties, the accounts, New, and Move, Delete, Rename and Add to a
group), so their functions and handlers live in its scope, where each named control is a variable
of its name. Their state is in one hashtable, `$console`: a handler that assigns a variable changes
its own copy only.

- **Read when drawn**: the objects of a container, a search, the properties are read in an action
  posted once the window drew the click (`Dispatcher.UIThread.Post`): a domain controller far away
  does not hold the click, and a reading another click made useless is left. What a change says in
  the status of the list waits for the list read again (`StatusAfterRead`, `SelectAfterRead`).
- **The menus of a right-click** are set when they open (`Opening`), for what was clicked: the
  items the object and the account allow, the separators between those shown; a menu with nothing
  to show does not open. The same functions (`UpdateObjectMenu`, `UpdateTreeMenu`) are called by
  the tests, as `ContextMenu.Open()` raises no `Opening`.
- **The windows of the actions** are made by functions of their own, owned by the console:
  `New-OADUCPropertiesWindow`, `New-OADUCNewObjectWindow`, `New-OADUCResetPasswordWindow`,
  `New-OADUCObjectActionWindow` (Delete, Rename, Move), `New-OADUCSelectObjectWindow` (Select
  Groups, Select Users, Contacts, Computers, or Groups), `New-OADUCResultantPasswordWindow` (its
  panel shared with the console of the password settings: `Get-OADUCResultantPasswordPanelXaml`,
  `Update-OADUCResultantPasswordPanel`). Their state is in the `Tag` of the window
  and of its buttons, never in a closure: a handler finds it in the control that raised it. OK
  calls the block the console gave (`-OnAccept`) with the answer and a context (`-Context`); an
  error of the block is said in the window, which stays open; else it closes.
- **A text typed** is followed through `PropertyChanged` of `TextBox.TextProperty`: `TextChanged`
  comes later, after the handler that changed the text of another box (the names of New Object
  that follow one another).

The console of the password settings (`Start-OADUCPasswordPolicyWindow`, behind
`Show-OADUCPasswordSettings`) is one function, its state in `$pso`; its window of a PSO
(`New-OADUCPasswordPolicyEditorWindow`) keeps its state in its `Tag` too. The variables of the
console have names of their own (`$psoUi`, `$psoWindow`): the block a window calls back once a PSO
is saved or deleted runs under the functions of that window, whose `$ui` would hide the one of the
console.

## The loop of a window

Avalonia set up with `SetupWithoutStarting()` runs no message loop by itself: each window runs its
own (`Invoke-OADUCWindowLoop`, `Dispatcher.UIThread.MainLoop`) until it is closed, and the call
blocks until then. The handler that stops the loop holds the token of its own window
(`GetNewClosure`): closing a window stops its loop only. In HGPM, a handler that looked for the
token when it ran found the one of the window whose code was running then: closing the launcher
stopped the loop of a console opened from it, whose window stayed open without its code.

On Windows, a window is made topmost for a moment, then activated (`Show-OADUCWindow`): a process
started from a terminal would open it behind the terminal.

## An error no handler caught

An error that escapes a handler (a click, a timer, an action posted) does not close the window: the
loop of each window (`Invoke-OADUCWindowLoop -KeepOpenOnError`) takes it from
`Dispatcher.UIThread.UnhandledException`, shows it in a notification of the window (at the top
right, for 30 seconds, three at most), and writes it to the technical log (`ERROR`, the title of
the window as its source, with the exception and the script and the line where it happened). The
same error again within 5 seconds is said once. The GUI tests open the windows without it: an
error there stops the loop, closes the window, and goes to the caller: the test fails.

## The consoles of the launcher

`Start-OADUC` shows a tile for each console. A click starts the console in a PowerShell process of
its own: the same `pwsh` and the same OADUC, `-NoProfile`, in the language of the launcher, with a
command that can be read in the list of the processes. On Windows the process has a hidden console
of its own: closing the terminal of the launcher does not close the consoles.

- Several consoles can be open at once, each with its own windows and loop; one that fails does
  not close the others, and they stay open once the launcher is closed.
- The tile of an open console is disabled until its process ends.
- A console that does not open says why: its process writes the reason to the technical log and
  to a file the launcher reads, and stops with the code 1; the launcher shows it.

Run in the process of the launcher, a console would run in its loop, the handlers of one window
would find the variables of another, and closing the launcher would stop the consoles opened from
it, as HGPM found.

## Long operations in the background { #long-operations-in-the-background }

A console runs what takes seconds or minutes in a worker (`OADUCWindowOperation.ps1`): a runspace
of its own, opened by `New-OADUCWindowWorker`, with OADUC imported in it once (some seconds on
Windows, where the module is scanned; the first operation waits for it). The window stays drawn
and answers meanwhile. No window of this version runs an operation there yet: its tests run it in
a window of their own.

- `Start-OADUCWindowOperation` runs a block in the worker, one at a time: a second one is refused
  while one runs. What the block returns comes back to the window on its thread (`-Done`), or its
  error (`-Failed`).
- `Stop-OADUCWindowOperation` cancels it: the pipeline of the worker is stopped between two
  commands (a call to a domain controller ends first), then `-Cancelled` is called.
- The block runs in the scope of the module in the worker: it finds the functions of OADUC, not the
  variables of the window; what it needs is given with `-ArgumentList`. The objects of OADUC go to
  the worker and back as they are, as its classes are the same types in both runspaces. The worker
  gets the language and the configuration of the domain of the window when the operation starts.
- Without a worker (`-Worker $null`), the block runs on the thread of the window, posted: the GUI
  tests do it where their mocks are.

!!! note "Classes and runspaces"
    A method of a class of OADUC that calls the module runs in the runspace that calls it, in its
    own import of OADUC: called in the worker, it finds the state of the module of the worker, the
    add-ons that runspace loaded, not those of the window. The GUI test checks it: an add-on of the
    window and another of the worker, and a change made in the worker refused by the add-on of the
    worker. The timer of an operation runs `Start-Sleep -Milliseconds 0` every 5 ms, so that the
    runspace of the window takes a call made to it from another thread between two commands of its
    pipeline, not only once the loop of the window ends. `[NoRunspaceAffinity()]` on the classes is
    not the way: their methods would look for the functions of the module in the session of the
    caller, where a closure or a script of the user does not have them.

## Tests of the window

`Start-OADUCLauncherWindow -OnShown { param($Ui) ... }` (and `Start-OADUCUsersWindow`,
`Start-OADUCPasswordPolicyWindow`, `Start-OADUCAuditLogWindow`, the private functions behind
`Start-OADUC`, `Show-OADUCUsersAndComputers`, `Show-OADUCPasswordSettings` and
`Show-OADUCAuditLog`) opens the real window and runs the
block once it is shown, with its controls by name: the GUI tests click, type and check what the
window shows, then the window closes, and an error of the block is the error of the call. They run
on Windows and in the X session of a Linux computer (Xvfb in the CI), and are skipped when the
Avalonia runtime is not installed ([tests](tests.md)).
