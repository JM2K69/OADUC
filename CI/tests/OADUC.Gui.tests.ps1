#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# GUI tests: each test opens a real window of OADUC (through the -OnShown hook of its private
# Start-OADUC*Window function), drives its controls, then the window closes. They are skipped when
# the Avalonia runtime is not installed (Install-OADUCAvaloniaRuntime, or the first Start-OADUC).
BeforeDiscovery {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

InModuleScope -ModuleName OADUC {
    # Evaluated during discovery, here and not in BeforeDiscovery: InModuleScope runs this block
    # in the module scope, where the variables of the test file are not visible (-Skip:$null).
    $Rid = Get-OADUCAvaloniaRid
    $AvaloniaMissing = -not (Get-OADUCAvaloniaPath -Rid $Rid)
    if ($AvaloniaMissing) {
        Write-Warning "Avalonia runtime not installed for ${Rid}: GUI tests skipped (Install-OADUCAvaloniaRuntime)."
    }

    BeforeAll {
        $SamplePath = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'Samples' 'Directory.sample.json'

        # Runs the Avalonia loop (platform events included) until $Until is true or the timeout,
        # instead of blocking the UI thread: the X11 clipboard answers through window messages.
        function Invoke-UiLoop {
            param([scriptblock]$Until = { $false }, [int]$TimeoutMilliseconds = 5000)
            $Frame = [Avalonia.Threading.DispatcherFrame]::new()
            $Timer = [Avalonia.Threading.DispatcherTimer]::new()
            $Timer.Interval = [TimeSpan]::FromMilliseconds(20)
            $Deadline = [DateTime]::UtcNow.AddMilliseconds($TimeoutMilliseconds)
            $Timer.Add_Tick({
                if ((& $Until) -or [DateTime]::UtcNow -gt $Deadline) {
                    $Timer.Stop()
                    $Frame.Continue = $false
                }
            }.GetNewClosure())
            $Timer.Start()
            [Avalonia.Threading.Dispatcher]::UIThread.PushFrame($Frame)
        }

        function Invoke-Click {
            param($Control)
            $ClickEvent = if ($Control -is [Avalonia.Controls.MenuItem]) { [Avalonia.Controls.MenuItem]::ClickEvent } else { [Avalonia.Controls.Button]::ClickEvent }
            $Control.RaiseEvent([Avalonia.Interactivity.RoutedEventArgs]::new($ClickEvent))
        }

        # Two consoles for the launcher: the audit log, and another one, to see the tiles apart.
        function Get-TestLauncherTool {
            @(Get-OADUCLauncherTool) + @(@{ Command = 'Show-OADUCTestConsole'; Title = 'Test Console'; Description = 'A console of the tests'; Icon = 'people' })
        }
    }

    Describe 'Launcher window' -Skip:$AvaloniaMissing {
        It 'Shows a tile for each console, and a click opens it in a process of its own, in the language of the launcher' {
            @(Get-OADUCLauncherTool).Command | Should -Be @('Show-OADUCUsersAndComputers', 'Show-OADUCPasswordSettings', 'Show-OADUCDelegation', 'Show-OADUCDnsManager', 'Show-OADUCDhcpManager', 'Show-OADUCAuditLog', 'Show-OADUCConfiguration') -Because 'the console of the users and computers first'
            $script:LauncherProcess = [pscustomobject]@{ HasExited = $false; ExitCode = 0 }
            Mock Start-OADUCToolProcess { [pscustomobject]@{ Process = $script:LauncherProcess; ProblemPath = $null } }
            Start-OADUCLauncherWindow -Tools (Get-TestLauncherTool) -OnShown {
                param($Ui)
                $Ui.Window.Icon | Should -Not -BeNullOrEmpty -Because 'the logo is the icon of the window'
                $Ui.logoImage.Source.PixelSize.Width | Should -Be 256
                @($Ui.Tiles.Tag.Command) | Should -Be @('Show-OADUCUsersAndComputers', 'Show-OADUCPasswordSettings', 'Show-OADUCDelegation', 'Show-OADUCDnsManager', 'Show-OADUCDhcpManager', 'Show-OADUCAuditLog', 'Show-OADUCConfiguration', 'Show-OADUCTestConsole')
                $Ui.Tiles[0].Content.Children[1].Text | Should -Be 'Users and Computers'
                $Ui.Tiles[1].Content.Children[1].Text | Should -Be 'Password Settings'
                $Ui.Tiles[2].Content.Children[1].Text | Should -Be 'Delegation and Roles'
                $Ui.Tiles[3].Content.Children[1].Text | Should -Be 'DNS Manager'
                $Ui.Tiles[4].Content.Children[1].Text | Should -Be 'DHCP'
                $Ui.Tiles[5].Content.Children[1].Text | Should -Be 'Audit Log'
                $Ui.Tiles[6].Content.Children[1].Text | Should -Be 'Configuration'
                Invoke-Click $Ui.Tiles[0]
                $Ui.Tiles[0].IsEnabled | Should -BeFalse -Because 'its console runs'
                $Ui.Tiles[1].IsEnabled | Should -BeTrue -Because 'the other consoles open beside it'
                Invoke-UiLoop -TimeoutMilliseconds 700
                $Ui.Tiles[0].IsEnabled | Should -BeFalse -Because 'its process still runs'
                $script:LauncherProcess.HasExited = $true
                Invoke-UiLoop -Until { $Ui.Tiles[0].IsEnabled }
                $Ui.Tiles[0].IsEnabled | Should -BeTrue -Because 'the tile comes back once the console is closed'
                $Ui.statusTextBlock.IsVisible | Should -BeFalse
            }
            Should -Invoke Start-OADUCToolProcess -Times 1 -Exactly -ParameterFilter { $Command -eq 'Show-OADUCUsersAndComputers' -and $Language -eq 'en-US' }
        }

        It 'Says in About the version of OADUC installed and where, and links to its documentation and its source code' {
            $Installed = Get-OADUCModuleVersion
            try {
                Start-OADUCLauncherWindow -Tools (Get-OADUCLauncherTool) -OnShown {
                    param($Ui)
                    $Ui.aboutPanel.IsVisible | Should -BeFalse
                    $Ui.aboutButtonText.Text | Should -Be 'About'
                    Invoke-Click $Ui.aboutButton
                    $Ui.aboutPanel.IsVisible | Should -BeTrue
                    $Ui.aboutVersionTextBlock.Text | Should -Be "Version $($Installed.Version)"
                    $Ui.aboutPathTextBlock.Text | Should -Be "Installed in $($Installed.Path)"
                    $Ui.aboutRuntimeTextBlock.Text | Should -BeLike "PowerShell $($PSVersionTable.PSVersion) on *"
                    $Ui.aboutDescriptionTextBlock.Text | Should -BeLike 'The users, groups, computers and organizational units of Samba AD and Active Directory*'
                    $Ui.aboutDocsLink.NavigateUri | Should -Be ([uri]'https://jm2k69.github.io/OADUC/en/')
                    $Ui.aboutSourceLink.NavigateUri | Should -Be ([uri]'https://github.com/JM2K69/OADUC')
                    Invoke-Click $Ui.aboutCloseButton
                    $Ui.aboutPanel.IsVisible | Should -BeFalse

                    # Escape closes it too; in French, its texts and the documentation in French.
                    $Ui.languageComboBox.SelectedItem = @($Ui.languageComboBox.Items | Where-Object Tag -EQ 'fr-FR')[0]
                    Invoke-Click $Ui.aboutButton
                    $Ui.aboutButtonText.Text | Should -Be ([char]0xC0 + ' propos')
                    $Ui.aboutDescriptionTextBlock.Text | Should -BeLike 'Les utilisateurs, groupes, ordinateurs*'
                    $Ui.aboutDocsLink.NavigateUri | Should -Be ([uri]'https://jm2k69.github.io/OADUC/fr/')
                    $Escape = [Avalonia.Input.KeyEventArgs]::new()
                    $Escape.RoutedEvent = [Avalonia.Input.InputElement]::KeyDownEvent
                    $Escape.Key = [Avalonia.Input.Key]::Escape
                    $Ui.Window.RaiseEvent($Escape)
                    $Ui.aboutPanel.IsVisible | Should -BeFalse
                }
            } finally {
                # The language chosen is kept for the next start: not for the next tests.
                Set-OADUCUserSetting -Values @{ Language = $null } -Confirm:$false
                $null = Set-OADUCLanguage -Language 'en-US'
            }
        }

        It 'Starts a console in a PowerShell process of its own, which says why it did not open' {
            # A command without -Language: the console process stops on its error, and writes it.
            $Started = Start-OADUCToolProcess -Command 'Get-Date' -Language 'en-US'
            try {
                $Started.Process.StartInfo.ArgumentList | Should -Contain '-NoProfile'
                ($Started.Process.StartInfo.ArgumentList | Select-Object -Last 1) | Should -BeLike "Import-Module -Name '*OADUC.psd1'; & (Get-Module -Name 'OADUC') { Invoke-OADUCLauncherTool @args } 'Get-Date' 'en-US' '*'"
                $Started.Process.WaitForExit(120000) | Should -BeTrue
                $Started.Process.ExitCode | Should -Be 1
                Read-OADUCToolProblem -Path $Started.ProblemPath | Should -BeLike "*parameter*'Language'*"
                Test-Path -LiteralPath $Started.ProblemPath | Should -BeFalse -Because 'the launcher reads it once'
            } finally {
                if (-not $Started.Process.HasExited) { $Started.Process.Kill() }
            }
        }

        It 'Gives its theme to every window: those open, and those opened after' {
            try {
                $Seen = @{}
                Start-OADUCLauncherWindow -Tools (Get-OADUCLauncherTool) -OnShown {
                    param($Ui)
                    $Before = $Ui.Window.RequestedThemeVariant
                    Invoke-Click $Ui.themeToggleButton
                    $Ui.Window.RequestedThemeVariant | Should -Not -Be $Before
                    $Seen.Theme = $Ui.Window.RequestedThemeVariant
                    $Seen.Text = $Ui.themeToggleText.Text
                    # Kept for the consoles the launcher starts in their own processes.
                    (Get-OADUCUserSetting).Theme | Should -Be "$($Seen.Theme)"
                }
                Start-OADUCAuditLogWindow -Path (Join-Path $TestDrive 'NoLog') -OnShown {
                    param($Ui)
                    $Ui.Window.RequestedThemeVariant | Should -Be $Seen.Theme -Because 'a console opened after starts on the theme chosen'
                    $Ui.themeToggleText.Text | Should -Be $Seen.Text
                    # A window open changes with the theme chosen in another one.
                    $Other = [Avalonia.Controls.Window]::new()
                    Register-OADUCThemeWindow -Window $Other
                    $Other.RequestedThemeVariant | Should -Be $Seen.Theme
                    Invoke-Click $Ui.themeToggleButton
                    $Other.RequestedThemeVariant | Should -Be $Ui.Window.RequestedThemeVariant
                    $Other.RequestedThemeVariant | Should -Not -Be $Seen.Theme
                    $Other.Close()
                }
            } finally {
                $script:OADUCThemeDark = $null
                Set-OADUCUserSetting -Values @{ Theme = $null } -Confirm:$false
            }
        }

        It 'Follows the theme chosen in the console of another process' {
            try {
                Set-OADUCUserSetting -Values @{ Theme = 'Light' } -Confirm:$false
                $script:OADUCThemeDark = $null
                Start-OADUCLauncherWindow -Tools (Get-OADUCLauncherTool) -OnShown {
                    param($Ui)
                    "$($Ui.Window.RequestedThemeVariant)" | Should -Be 'Light' -Because 'it starts on the theme of the settings'
                    # Another process writes its choice in the settings of the user.
                    Start-Sleep -Milliseconds 50
                    $Settings = Get-OADUCUserSetting
                    $Settings.Theme = 'Dark'
                    $Settings | ConvertTo-Json | Set-Content -LiteralPath (Get-OADUCUserSettingPath) -Encoding utf8
                    Invoke-UiLoop -Until { "$($Ui.Window.RequestedThemeVariant)" -eq 'Dark' } -TimeoutMilliseconds 4000
                    "$($Ui.Window.RequestedThemeVariant)" | Should -Be 'Dark'
                    $Ui.themeToggleText.Text | Should -Be 'Light mode'
                }
            } finally {
                $script:OADUCThemeDark = $null
                Set-OADUCUserSetting -Values @{ Theme = $null } -Confirm:$false
            }
        }

        It 'Says why a console did not open' {
            $script:LauncherProblem = Join-Path $TestDrive "problem-$([guid]::NewGuid()).txt"
            Set-Content -LiteralPath $script:LauncherProblem -Value 'no display'
            Mock Start-OADUCToolProcess { [pscustomobject]@{ Process = [pscustomobject]@{ HasExited = $true; ExitCode = 1 }; ProblemPath = $script:LauncherProblem } }
            Start-OADUCLauncherWindow -Tools (Get-OADUCLauncherTool) -OnShown {
                param($Ui)
                Invoke-Click $Ui.Tiles[0]
                Invoke-UiLoop -Until { $Ui.statusTextBlock.IsVisible }
                $Ui.statusTextBlock.IsVisible | Should -BeTrue
                $Ui.statusTextBlock.Text | Should -Be 'Show-OADUCUsersAndComputers did not open: no display'
                $Ui.Tiles[0].IsEnabled | Should -BeTrue
            }
            Test-Path -LiteralPath $script:LauncherProblem | Should -BeFalse
        }

        It 'Stops the loop of its own window only: another window opened from its loop keeps running' {
            Initialize-OADUCAvaloniaRuntime
            $A = [Avalonia.Controls.Window]::new()
            $B = [Avalonia.Controls.Window]::new()
            $State = @{ OpenWhenItsLoopStopped = $null; Guarded = $false }
            # The handlers find $A, $B and $State here (no closure): this block runs both loops.
            # B is closed half a second after it is shown; never a hang: after 10 seconds both
            # windows are closed, and the test fails.
            $Later = [Avalonia.Threading.DispatcherTimer]::new()
            $Later.Interval = [TimeSpan]::FromMilliseconds(500)
            $Later.Add_Tick({ $Later.Stop(); $B.Close() })
            $Guard = [Avalonia.Threading.DispatcherTimer]::new()
            $Guard.Interval = [TimeSpan]::FromSeconds(10)
            $Guard.Add_Tick({ $Guard.Stop(); $State.Guarded = $true; $B.Close(); $A.Close() })
            try {
                $A.Show()
                $Guard.Start()
                # B runs its loop inside the loop of A, as a console would run inside the launcher;
                # A (the launcher) is closed meanwhile.
                [Avalonia.Threading.Dispatcher]::UIThread.Post([System.Action] {
                        $B.Show()
                        $Later.Start()
                        [Avalonia.Threading.Dispatcher]::UIThread.Post([System.Action] { $A.Close() })
                        Invoke-OADUCWindowLoop -Window $B
                        $State.OpenWhenItsLoopStopped = $B.IsVisible
                        if ($B.IsVisible) { $B.Close() }
                    })
                Invoke-OADUCWindowLoop -Window $A
            } finally {
                $Later.Stop()
                $Guard.Stop()
                if ($B.IsVisible) { $B.Close() }
                if ($A.IsVisible) { $A.Close() }
            }
            $State.Guarded | Should -BeFalse -Because 'both loops stopped once their windows were closed'
            $State.OpenWhenItsLoopStopped | Should -BeFalse -Because 'closing A stopped the loop of A only: B ran until it was closed'
        }

        It 'Says why a console was not started' {
            Mock Start-OADUCToolProcess { throw 'pwsh is not found: /opt/pwsh' }
            Start-OADUCLauncherWindow -Tools (Get-OADUCLauncherTool) -OnShown {
                param($Ui)
                Invoke-Click $Ui.Tiles[0]
                $Ui.statusTextBlock.IsVisible | Should -BeTrue
                $Ui.statusTextBlock.Text | Should -Be 'Show-OADUCUsersAndComputers did not open: pwsh is not found: /opt/pwsh'
                $Ui.Tiles[0].IsEnabled | Should -BeTrue
            }
        }

        It 'Speaks French' {
            try {
                $null = Set-OADUCLanguage -Language 'fr-FR'
                Start-OADUCLauncherWindow -Tools (Get-OADUCLauncherTool) -Language 'fr-FR' -OnShown {
                    param($Ui)
                    $Ui.Tiles[0].Content.Children[1].Text | Should -Be 'Utilisateurs et ordinateurs'
                    $Ui.Tiles[1].Content.Children[1].Text | Should -Be "Param`u{E8}tres de mot de passe"
                    $Ui.Tiles[2].Content.Children[1].Text | Should -Be "D`u{E9}l`u{E9}gation et r`u{F4}les"
                    $Ui.Tiles[3].Content.Children[1].Text | Should -Be 'Gestionnaire DNS'
                    $Ui.Tiles[4].Content.Children[1].Text | Should -Be 'DHCP'
                    $Ui.Tiles[4].Content.Children[2].Text | Should -Be "Les serveurs DHCP de Windows, Kea et ISC dhcpd : leurs `u{E9}tendues, baux, r`u{E9}servations et options"
                    $Ui.Tiles[5].Content.Children[1].Text | Should -Be "Journal d'audit"
                    $Ui.themeToggleText.Text | Should -BeIn 'Mode sombre', 'Mode clair'
                }
            } finally { $null = Set-OADUCLanguage -Language 'en-US' }
        }

        It 'Changes its language in its list: its texts at once, the consoles opened after, and the next start' {
            $SettingsBefore = $env:OADUC_SETTINGS_PATH
            try {
                $env:OADUC_SETTINGS_PATH = Join-Path $TestDrive "settings-$([guid]::NewGuid()).json"
                Mock Start-OADUCToolProcess { [pscustomobject]@{ Process = [pscustomobject]@{ HasExited = $true; ExitCode = 0 }; ProblemPath = $null } }
                Start-OADUCLauncherWindow -Tools (Get-OADUCLauncherTool) -Language 'en-US' -OnShown {
                    param($Ui)
                    @($Ui.languageComboBox.Items.Tag) | Should -Be @('en-US', 'fr-FR')
                    $Ui.languageComboBox.SelectedItem.Tag | Should -Be 'en-US'
                    $Ui.languageComboBox.Items[1].Content | Should -Be ('Fran' + [char]0xE7 + 'ais')
                    $Ui.languageComboBox.SelectedIndex = 1
                    $Ui.subtitleTextBlock.Text | Should -Be 'Choisissez une console'
                    $Ui.themeToggleText.Text | Should -BeIn 'Mode sombre', 'Mode clair'
                    $Ui.toolsPanel.Children[0].Content.Children[1].Text | Should -Be 'Utilisateurs et ordinateurs'
                    Invoke-Click $Ui.toolsPanel.Children[0]
                    Invoke-UiLoop -Until { $Ui.toolsPanel.Children[0].IsEnabled }
                }
                Should -Invoke Start-OADUCToolProcess -Times 1 -Exactly -ParameterFilter { $Command -eq 'Show-OADUCUsersAndComputers' -and $Language -eq 'fr-FR' }
                (Get-OADUCUserSetting).Language | Should -Be 'fr-FR'
                Mock Start-OADUCLauncherWindow { }
                Start-OADUC
                Should -Invoke Start-OADUCLauncherWindow -Times 1 -Exactly -ParameterFilter { $Language -eq 'fr-FR' }
                Start-OADUC -Language en-US
                Should -Invoke Start-OADUCLauncherWindow -Times 1 -Exactly -ParameterFilter { $Language -eq 'en-US' }
            } finally {
                $env:OADUC_SETTINGS_PATH = $SettingsBefore
                $null = Set-OADUCLanguage -Language 'en-US'
            }
        }
    }

    Describe 'Users and Computers window' -Skip:$AvaloniaMissing {
        BeforeAll {
            $Paris = 'OU=Users,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
            # Until the objects of the container listed are read (posted after the selection).
            function Wait-ObjectList {
                param($Ui)
                Invoke-UiLoop -Until { $Ui.Console.Reading -and $Ui.Console.Reading.Done }
            }
            # The controls of a page of a window of the properties: the grid of its fields, its list.
            function Get-TestPageControl {
                param($Tab)
                @($Tab.Content.Content.Children)
            }
            function Send-TestKey {
                param($Control, [Avalonia.Input.Key]$Key)
                $KeyEvent = [Avalonia.Input.KeyEventArgs]::new()
                $KeyEvent.RoutedEvent = [Avalonia.Input.InputElement]::KeyDownEvent
                $KeyEvent.Key = $Key
                $Control.RaiseEvent($KeyEvent)
            }
        }

        It 'Shows the tree of the domain, the domain selected and open, the containers of the advanced view hidden' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                $Ui.Window.Title | Should -Be 'Users and Computers'
                $Ui.Window.Icon | Should -Not -BeNullOrEmpty
                $Root = @($Ui.domainTreeView.ItemsSource)[0]
                $Root.Header | Should -Be 'corp.contoso.com'
                $Root.IsExpanded | Should -BeTrue
                @($Root.Children.Header) | Should -Be @('Builtin', 'Computers', 'Disabled Objects', 'Domain Controllers', 'ForeignSecurityPrincipals', 'Managed Service Accounts', 'Servers', 'Sites', 'Staging', 'Tier 0', 'Users')
                @($Root.Children.Header) | Should -Not -Contain 'System' -Because 'kept for the advanced view'
                $Ui.domainTreeView.SelectedItem | Should -Be $Root
                $Ui.treeTitleTextBlock.Text | Should -Be 'corp.contoso.com'
                $Ui.subtitleTextBlock.Text | Should -Be 'corp.contoso.com - read from a file'
                $Ui.demoBanner.IsVisible | Should -BeFalse
                Wait-ObjectList $Ui
                $Ui.containerTitleTextBlock.Text | Should -Be 'corp.contoso.com'
                @($Ui.objectGrid.ItemsSource | Where-Object IsContainer).Count | Should -Be 11 -Because 'the containers of the domain are in its list too'
            }
        }

        It 'Lists the containers and objects of the selected container, their type and icon, a disabled account greyed' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                Wait-ObjectList $Ui
                & $Ui.OpenContainer $Paris
                Wait-ObjectList $Ui
                $Ui.domainTreeView.SelectedItem.Tag.DistinguishedName | Should -Be $Paris
                $Ui.containerTitleTextBlock.Text | Should -Be 'Users'
                $Ui.containerPathTextBlock.Text | Should -Be $Paris
                $Rows = @($Ui.objectGrid.ItemsSource)
                @($Rows.Name) | Should -Be @('Alice Martin', 'Bob Durand', 'Claire Petit', 'Paul Lambert (supplier)')
                @($Rows.Type) | Should -Be @('User', 'User', 'User', 'Contact')
                ($Rows | Where-Object Name -EQ 'Claire Petit').IconBrush | Should -Be '#8A8886' -Because 'a disabled account is greyed'
                ($Rows | Where-Object Name -EQ 'Alice Martin').IconData | Should -Be (Get-OADUCIconData -Name 'person')
                $Ui.objectCountTextBlock.Text | Should -Be '4 object(s)'
                $Ui.objectGrid.IsVisible | Should -BeTrue
                # The tree drawn open down to it.
                $Sites = @(@($Ui.domainTreeView.ItemsSource)[0].Children | Where-Object Header -EQ 'Sites')[0]
                $Sites.IsExpanded | Should -BeTrue

                & $Ui.OpenContainer 'CN=Users,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                $Rows = @($Ui.objectGrid.ItemsSource)
                ($Rows | Where-Object Name -EQ 'Domain Admins').Type | Should -Be 'Security Group - Global'
                ($Rows | Where-Object Name -EQ 'Enterprise Admins').Type | Should -Be 'Security Group - Universal'
                ($Rows | Where-Object Name -EQ 'Domain Admins').IconData | Should -Be (Get-OADUCIconData -Name 'people')
                & $Ui.OpenContainer 'OU=Groups,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                @($Ui.objectGrid.ItemsSource | ForEach-Object Type) | Should -Be @('Security Group - Global', 'Security Group - Domain Local', 'Distribution Group - Universal')
                & $Ui.OpenContainer 'OU=Domain Controllers,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                @($Ui.objectGrid.ItemsSource)[0].IconData | Should -Be (Get-OADUCIconData -Name 'server') -Because 'a domain controller'
            }
        }

        It 'Lists the containers of a container first, and a double-click on one opens it' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer 'OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                $Rows = @($Ui.objectGrid.ItemsSource)
                @($Rows.Name) | Should -Be @('Groups', 'Users', 'Workstations')
                @($Rows.Type) | Should -Be @('Organizational unit', 'Organizational unit', 'Organizational unit')
                $Ui.objectGrid.SelectedItem = $Rows[1]
                $Ui.objectGrid.RaiseEvent([Avalonia.Input.TappedEventArgs]::new([Avalonia.Input.Gestures]::DoubleTappedEvent, $null))
                Wait-ObjectList $Ui
                $Ui.containerPathTextBlock.Text | Should -Be $Paris
                @($Ui.objectGrid.ItemsSource).Count | Should -Be 4
            }
        }

        It 'Shows the containers and objects of the advanced view with Advanced Features' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $null = $Directory.AddObject([OADUCObject]@{ Name = 'Hall Printer'; DistinguishedName = "CN=Hall Printer,$Paris"; ObjectClass = 'printQueue'; IsAdvanced = $true })
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer $Paris
                Wait-ObjectList $Ui
                @($Ui.objectGrid.ItemsSource).Count | Should -Be 4
                $Ui.advancedToggleButton.IsChecked = $true
                Wait-ObjectList $Ui
                $Ui.Console.Advanced | Should -BeTrue
                @(@($Ui.domainTreeView.ItemsSource)[0].Children.Header) | Should -Contain 'System'
                $Ui.containerPathTextBlock.Text | Should -Be $Paris -Because 'the container selected stays'
                @($Ui.objectGrid.ItemsSource).Name | Should -Contain 'Hall Printer'
                (@($Ui.objectGrid.ItemsSource) | Where-Object Name -EQ 'Hall Printer').Type | Should -Be 'Printer'
                $Ui.advancedToggleButton.IsChecked = $false
                Wait-ObjectList $Ui
                @(@($Ui.domainTreeView.ItemsSource)[0].Children.Header) | Should -Not -Contain 'System'
                @($Ui.objectGrid.ItemsSource).Count | Should -Be 4
            }
        }

        It 'Reads the containers of the advanced view from the domain controller the first time' {
            $Directory = [OADUCLdapDirectory]::new('corp.contoso.com', 'DC=corp,DC=contoso,DC=com', 'dc1.corp.contoso.com', 'Samba AD')
            # In the scope of the module: the mock runs from a method of the class, which does not see the test.
            $script:AdvancedDirectory = $Directory
            Mock Read-OADUCContainerObject { }
            Mock Read-OADUCAdvancedContainer {
                $System = $script:AdvancedDirectory.AddContainer($script:AdvancedDirectory.Domain, 'System', 'CN=System,DC=corp,DC=contoso,DC=com', 'Container')
                $System.IsAdvanced = $true
            }
            Mock Get-OADUCStatusBarItem { }
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                $Ui.advancedToggleButton.IsChecked = $true
                Wait-ObjectList $Ui
                $Ui.advancedToggleButton.IsChecked = $false
                $Ui.advancedToggleButton.IsChecked = $true
                Wait-ObjectList $Ui
                @(@($Ui.domainTreeView.ItemsSource)[0].Children.Header) | Should -Be @('System')
            }
            Should -Invoke Read-OADUCAdvancedContainer -Times 1 -Exactly -Because 'read once'
        }

        It 'Says why the objects of a container cannot be read, in the list and the technical log' {
            $Directory = [OADUCLdapDirectory]::new('corp.contoso.com', 'DC=corp,DC=contoso,DC=com', 'dc1.corp.contoso.com', 'Samba AD')
            $Directory.Account = 'CORP\admin'
            Mock Read-OADUCContainerObject { throw 'The server is not operational.' }
            Mock Write-OADUCLogEntry { }
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                Wait-ObjectList $Ui
                $Ui.objectStatusTextBlock.Text | Should -Be 'The objects of corp.contoso.com cannot be read: The server is not operational.'
                $Ui.subtitleTextBlock.Text | Should -Be 'corp.contoso.com - dc1.corp.contoso.com (Samba AD) - Connected as CORP\admin'
                @($Ui.statusBarList.ItemsSource).Text | Should -Contain 'DC dc1.corp.contoso.com (Samba AD)'
            }
            Should -Invoke Write-OADUCLogEntry -ParameterFilter { $Level -eq 'Error' -and $Source -eq 'Users and Computers' }
        }

        It 'Reads the domain again with Refresh, the container selected kept' {
            $Directory = [OADUCLdapDirectory]::new('corp.contoso.com', 'DC=corp,DC=contoso,DC=com', 'dc1.corp.contoso.com', 'Samba AD')
            $null = $Directory.AddContainer($Directory.Domain, 'Users', 'CN=Users,DC=corp,DC=contoso,DC=com', 'Container')
            $script:Again = [OADUCLdapDirectory]::new('corp.contoso.com', 'DC=corp,DC=contoso,DC=com', 'dc2.corp.contoso.com', 'Samba AD')
            $null = $script:Again.AddContainer($script:Again.Domain, 'Users', 'CN=Users,DC=corp,DC=contoso,DC=com', 'Container')
            $null = $script:Again.AddContainer($script:Again.Domain, 'New OU', 'OU=New OU,DC=corp,DC=contoso,DC=com', 'OrganizationalUnit')
            # By name, as Get-OADUCDirectory gives them.
            $script:Again.SortContainers()
            Mock Read-OADUCContainerObject { }
            Mock Get-OADUCDirectory { $script:Again }
            Mock Use-OADUCDomainConfiguration { }
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer 'CN=Users,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                Invoke-Click $Ui.refreshButton
                Wait-ObjectList $Ui
                $Ui.Console.Directory | Should -Be $script:Again
                @(@($Ui.domainTreeView.ItemsSource)[0].Children.Header) | Should -Be @('New OU', 'Users')
                $Ui.containerPathTextBlock.Text | Should -Be 'CN=Users,DC=corp,DC=contoso,DC=com'
                $Ui.subtitleTextBlock.Text | Should -BeLike 'corp.contoso.com - dc2.corp.contoso.com*'
            }
            Should -Invoke Get-OADUCDirectory -Times 1 -Exactly -ParameterFilter { $Server -eq 'dc1.corp.contoso.com' }
        }

        It 'Says why the domain could not be read, and Refresh tries again' {
            Mock Get-OADUCDirectory { throw 'LDAP connection failed' }
            Mock Write-OADUCLogEntry { }
            Start-OADUCUsersWindow -Directory $null -DirectoryError 'The server is not operational.' -DomainParameters @{ Server = 'dc1.corp.contoso.com' } -OnShown {
                param($Ui)
                $Ui.treeEmptyTextBlock.IsVisible | Should -BeTrue
                $Ui.treeEmptyTextBlock.Text | Should -Be 'The domain could not be read: The server is not operational.'
                $Ui.domainTreeView.IsVisible | Should -BeFalse
                @($Ui.statusBarList.ItemsSource).Text | Should -Contain 'Domain controller not reached'
                $Ui.refreshButton.IsEnabled | Should -BeTrue
                Invoke-Click $Ui.refreshButton
                $Ui.treeEmptyTextBlock.Text | Should -Be 'The domain could not be read: LDAP connection failed'
            }
            Should -Invoke Get-OADUCDirectory -Times 1 -Exactly -ParameterFilter { $Server -eq 'dc1.corp.contoso.com' }
        }

        It 'Finds the objects of the selected container and below, lists them with their folder, and goes back to the container' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                $WaitSearch = { Invoke-UiLoop -Until { $Ui.Console.Search -and $Ui.Console.Search.Done } }
                & $Ui.OpenContainer 'OU=Sites,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                $Ui.objectGrid.Columns[3].IsVisible | Should -BeFalse -Because 'the folder of the objects of a container is that container'
                $Ui.searchTextBox.Text = 'martin'
                $Enter = [Avalonia.Input.KeyEventArgs]::new()
                $Enter.RoutedEvent = [Avalonia.Input.InputElement]::KeyDownEvent
                $Enter.Key = [Avalonia.Input.Key]::Enter
                $Ui.searchTextBox.RaiseEvent($Enter)
                & $WaitSearch
                $Ui.Console.Mode | Should -Be 'Search'
                $Ui.containerTitleTextBlock.Text | Should -Be 'Search results'
                $Ui.containerPathTextBlock.Text | Should -Be 'Like "martin" in Sites and below'
                $Rows = @($Ui.objectGrid.ItemsSource)
                @($Rows.Name) | Should -Be @('Alice Martin') -Because 'Alice Martin (T0) is not below Sites'
                $Rows[0].Folder | Should -Be 'corp.contoso.com/Sites/Paris/Users'
                $Ui.objectGrid.Columns[3].IsVisible | Should -BeTrue
                Invoke-UiLoop -TimeoutMilliseconds 300
                $Ui.objectGrid.Columns[3].ActualWidth | Should -BeGreaterThan 100 -Because 'the folder, shown once the grid was laid out, gets its room'
                $Ui.searchClearButton.IsVisible | Should -BeTrue
                $Ui.objectCountTextBlock.Text | Should -Be '1 object(s) found'

                $Ui.searchTextBox.Text = ''
                $Ui.searchTypeComboBox.SelectedIndex = 2
                Invoke-Click $Ui.searchButton
                & $WaitSearch
                @($Ui.objectGrid.ItemsSource | ForEach-Object Name) | Should -Be @('GG-Paris-Helpdesk', 'GL-Paris-Share-RW', 'Paris - All')
                $Ui.containerPathTextBlock.Text | Should -Be 'Every object in Sites and below'
                $Ui.searchTextBox.Text = 'nobody'
                Invoke-Click $Ui.searchButton
                & $WaitSearch
                $Ui.objectGrid.IsVisible | Should -BeFalse
                $Ui.objectEmptyTextBlock.Text | Should -Be 'No object found.'

                $Escape = [Avalonia.Input.KeyEventArgs]::new()
                $Escape.RoutedEvent = [Avalonia.Input.InputElement]::KeyDownEvent
                $Escape.Key = [Avalonia.Input.Key]::Escape
                $Ui.searchTextBox.RaiseEvent($Escape)
                Wait-ObjectList $Ui
                $Ui.Console.Mode | Should -Be 'Container'
                $Ui.searchTextBox.Text | Should -BeNullOrEmpty
                $Ui.containerTitleTextBlock.Text | Should -Be 'Sites'
                $Ui.objectGrid.Columns[3].IsVisible | Should -BeFalse
                $Ui.searchClearButton.IsVisible | Should -BeFalse
            }
        }

        It 'Opens the container of an object found with Open the folder, the object selected; a double-click shows its properties' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                Wait-ObjectList $Ui
                $Ui.searchTextBox.Text = 'bob'
                & $Ui.Search
                Invoke-UiLoop -Until { $Ui.Console.Search -and $Ui.Console.Search.Done }
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource)[0]
                $Ui.objectGrid.RaiseEvent([Avalonia.Input.TappedEventArgs]::new([Avalonia.Input.Gestures]::DoubleTappedEvent, $null))
                $Ui.Console.PropertyWindows.Count | Should -Be 1
                $Ui.Console.PropertyWindows[0].Title | Should -Be 'Properties of Bob Durand'
                $Ui.Console.Mode | Should -Be 'Search' -Because 'the search stays'
                Invoke-Click $Ui.objectOpenFolderMenuItem
                Wait-ObjectList $Ui
                $Ui.Console.Mode | Should -Be 'Container'
                $Ui.containerPathTextBlock.Text | Should -Be $Paris
                $Ui.objectGrid.SelectedItem.Name | Should -Be 'Bob Durand'
            }
        }

        It 'Opens the properties of an object with a double-click: its pages on the left, its fields, its options, its groups' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer $Paris
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Alice Martin')[0]
                $Ui.objectGrid.RaiseEvent([Avalonia.Input.TappedEventArgs]::new([Avalonia.Input.Gestures]::DoubleTappedEvent, $null))
                $Ui.Console.Mode | Should -Be 'Container' -Because 'an object is not a container to open'
                $Ui.Console.PropertyWindows.Count | Should -Be 1
                $Properties = $Ui.Console.PropertyWindows[0]
                $Properties.Title | Should -Be 'Properties of Alice Martin'
                $Properties.Owner | Should -Be $Ui.Window -Because 'it closes with the console'
                $Properties.Icon | Should -Not -BeNullOrEmpty
                (Get-OADUCAvaloniaControl $Properties 'propertiesNameTextBlock').Text | Should -Be 'Alice Martin'
                (Get-OADUCAvaloniaControl $Properties 'propertiesTypeTextBlock').Text | Should -Be 'User'
                $Tabs = Get-OADUCAvaloniaControl $Properties 'propertyTabs'
                $Tabs.TabStripPlacement | Should -Be ([Avalonia.Controls.Dock]::Left) -Because 'the pages of an account would wrap on several rows above'
                @($Tabs.Items.Header) | Should -Be @('General', 'Address', 'Account', 'Profile', 'Telephones', 'Organization', 'Member Of', 'Object', 'Attributes')
                $Tabs.SelectedIndex | Should -Be 0
                $Fields = (Get-TestPageControl $Tabs.Items[0])[0]
                @($Fields.Children | Where-Object { $_ -is [Avalonia.Controls.TextBlock] -and $_ -isnot [Avalonia.Controls.SelectableTextBlock] } | ForEach-Object Text) | Should -Contain 'First name:'
                @($Fields.Children | Where-Object { $_ -is [Avalonia.Controls.Grid] } | ForEach-Object { $_.Children } | Where-Object { $_ -is [Avalonia.Controls.TextBox] } | ForEach-Object Text) | Should -Contain 'alice.martin@contoso.com' -Because 'a field that can be changed'
                $Options = @((Get-TestPageControl $Tabs.Items[2])[0].Children | Where-Object { $_ -is [Avalonia.Controls.CheckBox] })
                $Options.Count | Should -Be 8
                @($Options | Where-Object { -not $_.IsHitTestVisible } | ForEach-Object Content) | Should -Be @('Unlock account. This account is currently locked out') -Because 'Unlock only when the account is locked out'
                $MemberOf = Get-TestPageControl $Tabs.Items[6]
                $MemberOf[0] | Should -BeOfType ([Avalonia.Controls.DataGrid])
                @($MemberOf[0].ItemsSource.Name) | Should -Be @('Domain Users', 'GL-Paris-Share-RW')
                @($MemberOf[0].Columns.Header) | Should -Be @('Name', 'Folder')
                $MemberOf[1].Text | Should -Be 'Primary group: Domain Users'
                $Tabs.SelectedIndex = 6
                Invoke-UiLoop -TimeoutMilliseconds 200

                # Properties in the menu of the list opens another; Escape and Close close them.
                Invoke-Click $Ui.objectPropertiesMenuItem
                $Ui.Console.PropertyWindows.Count | Should -Be 2
                Send-TestKey $Properties ([Avalonia.Input.Key]::Escape)
                Invoke-UiLoop -Until { $Ui.Console.PropertyWindows.Count -eq 1 }
                $Ui.Console.PropertyWindows.Count | Should -Be 1
                Invoke-Click (Get-OADUCAvaloniaControl $Ui.Console.PropertyWindows[0] 'propertiesCloseButton')
                Invoke-UiLoop -Until { $Ui.Console.PropertyWindows.Count -eq 0 }
                $Ui.Console.PropertyWindows.Count | Should -Be 0
            }
        }

        It 'Shows a group with the page of every attribute in the advanced view, in French' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            try {
                Start-OADUCUsersWindow -Directory $Directory -Language 'fr-FR' -OnShown {
                    param($Ui)
                    $Ui.advancedToggleButton.IsChecked = $true
                    Wait-ObjectList $Ui
                    & $Ui.OpenContainer 'CN=Users,DC=corp,DC=contoso,DC=com'
                    Wait-ObjectList $Ui
                    & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Domain Admins')[0]
                    $Properties = $Ui.Console.PropertyWindows[0]
                    $Properties.Title | Should -Be ("Propri$([char]0xE9)t$([char]0xE9)s de Domain Admins")
                    $Tabs = Get-OADUCAvaloniaControl $Properties 'propertyTabs'
                    @($Tabs.Items.Header) | Should -Be @("G$([char]0xE9)n$([char]0xE9)ral", 'Membres', 'Membre de', "G$([char]0xE9)r$([char]0xE9) par", 'Objet', "S$([char]0xE9)curit$([char]0xE9)", 'Attributs')
                    $General = @((Get-TestPageControl $Tabs.Items[0])[0].Children | ForEach-Object Text)
                    $General | Should -Contain ("Nom du groupe (ant$([char]0xE9)rieur $([char]0xE0) Windows 2000) :")
                    $General | Should -Contain ("S$([char]0xE9)curit$([char]0xE9)")
                    $Editor = $Properties.Tag.AttributePanel
                    @($Editor.Grid.Columns.Header) | Should -Be @('Attribut', 'Valeur')
                    @($Editor.Grid.ItemsSource | Where-Object Name -EQ 'objectClass').Value | Should -Be 'top; group' -Because 'the names of the attributes as they are'
                    @($Editor.Grid.ItemsSource | Where-Object Name -EQ 'groupType').Value | Should -Be '0x80000002 = ( ACCOUNT_GROUP | SECURITY_ENABLED )'
                    $Editor.Only.Content | Should -Be 'Afficher uniquement les attributs qui ont des valeurs'
                    (Get-TestPageControl $Tabs.Items[1])[2].Text | Should -Be 'Aucun' -Because 'Domain Admins has no member in the sample'
                    (Get-TestPageControl $Tabs.Items[1])[2].IsVisible | Should -BeTrue
                }
            } finally { $null = Set-OADUCLanguage -Language 'en-US' }
        }

        It 'Changes the fields of the properties: Apply writes them, a refusal is said, OK writes and closes; the Attribute Editor' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer $Paris
                Wait-ObjectList $Ui
                & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Alice Martin')[0]
                $Properties = $Ui.Console.PropertyWindows[0]
                $State = $Properties.Tag
                $Apply = Get-OADUCAvaloniaControl $Properties 'propertiesApplyButton'
                @($Apply.IsVisible, $Apply.IsEnabled, (Get-OADUCAvaloniaControl $Properties 'propertiesCloseButton').Content) | Should -Be @($true, $false, 'Cancel')
                $Edit = { param($Label) @($State.Edits | Where-Object Label -EQ $Label)[0] }
                (& $Edit 'Job Title').Control.Text = 'Accountant'
                (& $Edit 'Office').Control.Text = 'Paris 2'
                (& $Edit 'Password never expires').Control.IsChecked = $true
                (& $Edit 'User must change password at next logon').Control.IsChecked = $true
                (& $Edit 'User logon name (pre-Windows 2000)').Control.Text = 'amartin2'
                (& $Edit 'Account expires').Control.Text = '2030-06-30'
                $Apply.IsEnabled | Should -BeTrue
                Invoke-Click $Apply
                $Read = $Directory.ReadAttributes($State.DistinguishedName)
                @($Read['title'][0], $Read['physicalDeliveryOfficeName'][0], $Read['sAMAccountName'][0], $Read['pwdLastSet'][0]) | Should -Be @('Accountant', 'Paris 2', 'amartin2', '0')
                ([int]$Read['userAccountControl'][0] -band 0x10000) | Should -Be 0x10000 -Because 'Password never expires'
                [datetime]::FromFileTimeUtc([long]$Read['accountExpires'][0]).ToLocalTime().Date | Should -Be ([datetime]::new(2030, 6, 30))
                $Apply.IsEnabled | Should -BeFalse -Because 'written, the fields read again'

                # A refusal is said under the pages: an account name used twice.
                (& $Edit 'User logon name (pre-Windows 2000)').Control.Text = 'bdurand'
                Invoke-Click $Apply
                (Get-OADUCAvaloniaControl $Properties 'propertiesErrorTextBlock').Text | Should -BeLike "*bdurand*is the one of Bob Durand*"
                (& $Edit 'User logon name (pre-Windows 2000)').Control.Text = 'amartin2'

                # The manager chosen in the window Select; OK writes and closes.
                Invoke-Click @((& $Edit 'Manager').Name.Parent.Children | Where-Object { $_ -is [Avalonia.Controls.Button] })[0]
                $Select = $State.SelectWindow.Tag
                $Select.Ui.selectSearchTextBox.Text = 'Bob'
                Invoke-OADUCSelectObjectFind -State $Select
                $Select.Ui.selectGrid.SelectedItems.Add(@($Select.Ui.selectGrid.ItemsSource)[0])
                Invoke-Click $Select.Ui.selectOkButton
                (& $Edit 'Manager').Name.Text | Should -Be 'Bob Durand'
                Invoke-Click (Get-OADUCAvaloniaControl $Properties 'propertiesOkButton')
                Invoke-UiLoop -Until { -not $Properties.IsVisible }
                $Properties.IsVisible | Should -BeFalse
                $Directory.ReadAttributes($State.DistinguishedName)['manager'] | Should -Be @("CN=Bob Durand,OU=Users,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com")

                # The Attribute Editor: an attribute of several values added, one the domain controller keeps refused.
                & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Alice Martin')[0]
                $Properties = @($Ui.Console.PropertyWindows)[-1]
                $State = $Properties.Tag
                $Editor = $State.AttributePanel
                @($Editor.Grid.ItemsSource | Where-Object Name -EQ 'title').Value | Should -Be 'Accountant'
                $Editor.Only.IsChecked = $false
                @($Editor.Grid.ItemsSource | Where-Object Name -EQ 'pager').Value | Should -Be '<not set>' -Because 'an attribute it may have, shown without a value'
                $Editor.Filter.Text = 'other'
                $Editor.Grid.SelectedItem = $null
                $Editor.Filter.Text = ''
                $Editor.Grid.SelectedItem = @($Editor.Grid.ItemsSource | Where-Object Name -EQ 'objectGUID')[0]
                Invoke-Click $Editor.Edit
                (Get-OADUCAvaloniaControl $Properties 'propertiesErrorTextBlock').Text | Should -Be "'objectGUID' is kept by the domain controller."
                $Directory.AttributeSchema = @{ otherTelephone = @{ Name = 'otherTelephone'; IsSingleValued = $false; Syntax = '2.5.5.12'; SystemOnly = $false } }
                $Editor.Only.IsChecked = $true
                $null = Set-OADUCObject -Directory $Directory -Identity $State.DistinguishedName -Replace @{ otherTelephone = '01 02' }
                & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Alice Martin')[0]
                $Properties = @($Ui.Console.PropertyWindows)[-1]
                $State = $Properties.Tag
                $State.AttributePanel.Grid.SelectedItem = @($State.AttributePanel.Grid.ItemsSource | Where-Object Name -EQ 'otherTelephone')[0]
                Invoke-Click $State.AttributePanel.Edit
                $Values = $State.EditorWindow.Tag
                @($Values.Ui.editorMultiPanel.IsVisible, $Values.Window.Title) | Should -Be @($true, 'Multi-valued String Editor')
                @($Values.Ui.editorValuesList.ItemsSource) | Should -Be @('01 02')
                $Values.Ui.editorAddTextBox.Text = '03 04'
                Invoke-Click $Values.Ui.editorAddButton
                Invoke-Click $Values.Ui.editorOkButton
                $Values.Window.IsVisible | Should -BeFalse
                $Directory.ReadAttributes($State.DistinguishedName)['otherTelephone'] | Should -Be @('01 02', '03 04')
                @($State.AttributePanel.Grid.ItemsSource | Where-Object Name -EQ 'otherTelephone').Value | Should -Be '01 02; 03 04' -Because 'the page read again'
            }
        }

        It 'Says why the properties of an object cannot be read, in the list and the technical log' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Mock New-OADUCPropertySheet { throw 'Insufficient access rights.' }
            Mock Write-OADUCLogEntry { }
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer $Paris
                Wait-ObjectList $Ui
                & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource)[0]
                $Ui.Console.PropertyWindows.Count | Should -Be 0
                $Ui.objectStatusTextBlock.Text | Should -Be 'The properties of Alice Martin cannot be read: Insufficient access rights.'
            }
            Should -Invoke Write-OADUCLogEntry -ParameterFilter { $Level -eq 'Error' -and $Source -eq 'Users and Computers' -and $Message -like 'The properties of CN=Alice Martin,*' }
        }

        It 'Disables and enables an account from the menu of the list, its row greyed, the menu showing what the account needs' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                # What the menu of the list shows, as its opening sets it.
                $ShowMenu = {
                    & $Ui.UpdateAccountMenu
                    @(foreach ($Item in 'objectEnableMenuItem', 'objectDisableMenuItem', 'objectResetPasswordMenuItem') { if ($Ui[$Item].IsVisible) { $Item } })
                }
                & $Ui.OpenContainer $Paris
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Alice Martin')[0]
                & $ShowMenu | Should -Be @('objectDisableMenuItem', 'objectResetPasswordMenuItem')
                Invoke-Click $Ui.objectDisableMenuItem
                $Row = $Ui.objectGrid.SelectedItem
                $Row.Name | Should -Be 'Alice Martin' -Because 'the row drawn again stays selected'
                $Row.IconBrush | Should -Be '#8A8886' -Because 'a disabled account is greyed'
                $Ui.objectStatusTextBlock.Text | Should -Be 'Object Alice Martin has been disabled.'
                $Directory.FindAccount('amartin').IsDisabled | Should -BeTrue
                & $ShowMenu | Should -Be @('objectEnableMenuItem', 'objectResetPasswordMenuItem')
                Invoke-Click $Ui.objectEnableMenuItem
                $Ui.objectGrid.SelectedItem.IconBrush | Should -Not -Be '#8A8886'
                $Ui.objectStatusTextBlock.Text | Should -Be 'Object Alice Martin has been enabled.'

                & $Ui.OpenContainer 'OU=Groups,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource)[0]
                @(& $ShowMenu) | Should -BeNullOrEmpty -Because 'a group has no account'
                & $Ui.OpenContainer 'OU=Workstations,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object { $_.Item -is [OADUCComputer] -and -not $_.Item.IsDisabled })[0]
                & $ShowMenu | Should -Be @('objectDisableMenuItem') -Because 'a computer has no password to reset'
                $Directory.IsReadOnly = $true
                @(& $ShowMenu) | Should -BeNullOrEmpty -Because 'nothing is changed in a directory read only'
            }
        }

        It 'Resets a password: the policy of the user said, the passwords checked, a refusal said, a password generated' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer 'OU=Admin Accounts,OU=Tier 0,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                & $Ui.ShowResetPassword @($Ui.objectGrid.ItemsSource)[0]
                $Reset = $Ui.Console.ResetPasswordWindow
                $Reset.Title | Should -Be 'Reset Password: Alice Martin (T0)'
                $Reset.Owner | Should -Be $Ui.Window
                $Dialog = $Reset.Tag.Ui
                $Dialog.resetPolicyTextBlock.Text | Should -BeLike 'The policy of this account (PSO - Tier 0 Admins) asks 20 characters at least. Three of *'
                $Dialog.resetLockoutTextBlock.Text | Should -Be 'Account lockout status on this domain controller: Unlocked'
                $Dialog.resetMustChangeCheckBox.IsChecked | Should -BeTrue
                $Dialog.resetUnlockCheckBox.Content | Should -Be "Unlock the user's account"
                Invoke-Click $Dialog.resetOkButton
                $Dialog.resetErrorTextBlock.Text | Should -Be 'Type the new password, or generate one.'
                $Dialog.resetPasswordTextBox.Text = 'Kp7#Wq2@xyzQ'
                $Dialog.resetConfirmTextBox.Text = 'Kp7#Wq2@xyzq'
                Invoke-Click $Dialog.resetOkButton
                $Dialog.resetErrorTextBlock.Text | Should -Be 'The passwords do not match.'
                $Dialog.resetConfirmTextBox.Text = 'Kp7#Wq2@xyzQ'
                Invoke-Click $Dialog.resetOkButton
                $Dialog.resetErrorTextBlock.Text | Should -BeLike "*policy 'PSO - Tier 0 Admins' of the account asks 20 characters at least*"
                $Ui.Console.ResetPasswordWindow | Should -Not -BeNullOrEmpty -Because 'a refusal keeps the window open'
                $Dialog.resetPasswordTextBox.RevealPassword | Should -BeFalse
                Invoke-Click $Dialog.resetGenerateButton
                $Dialog.resetPasswordTextBox.Text.Length | Should -BeGreaterOrEqual 20
                $Dialog.resetConfirmTextBox.Text | Should -BeExactly $Dialog.resetPasswordTextBox.Text
                $Dialog.resetPasswordTextBox.RevealPassword | Should -BeTrue -Because 'a password generated is shown, once'
                $Dialog.resetCopyButton.IsEnabled | Should -BeTrue
                Invoke-Click $Dialog.resetOkButton
                Invoke-UiLoop -Until { -not $Ui.Console.ResetPasswordWindow }
                $Ui.Console.ResetPasswordWindow | Should -BeNullOrEmpty
                $Ui.objectStatusTextBlock.Text | Should -Be 'The password for Alice Martin (T0) has been changed.'
                $Directory.FindAccount('adm-t0-amartin').PasswordLastSet | Should -BeNullOrEmpty -Because 'the user must change it at its next logon'
            }
        }

        It 'Makes a user from New of the menu of the list: its names filled as dsa.msc does, a password generated, the user selected in its container' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer $Paris
                Wait-ObjectList $Ui
                & $Ui.UpdateObjectMenu | Should -BeTrue
                $Ui.objectNewMenuItem.IsVisible | Should -BeTrue -Because 'New makes objects in the container listed'
                Invoke-Click $Ui.objectNewUserMenuItem
                $New = $Ui.Console.NewObjectWindow
                $New.Title | Should -Be 'New Object - User'
                $New.Owner | Should -Be $Ui.Window
                $Dialog = $New.Tag.Ui
                $Dialog.newUserPanel.IsVisible | Should -BeTrue
                $Dialog.newGroupPanel.IsVisible | Should -BeFalse
                $Dialog.newCreateInTextBlock.Text | Should -Be 'Create in: corp.contoso.com/Sites/Paris/Users'
                $Dialog.newSuffixTextBlock.Text | Should -Be '@corp.contoso.com'
                $Dialog.newSamPrefixTextBlock.Text | Should -Be 'CORP\'
                $Dialog.newFirstNameTextBox.Text = 'Zoe'
                $Dialog.newLastNameTextBox.Text = 'Martin'
                $Dialog.newFullNameTextBox.Text | Should -Be 'Zoe Martin' -Because 'made from the first and last names'
                $Dialog.newLogonTextBox.Text = 'zmartin'
                $Dialog.newSamTextBox.Text | Should -Be 'zmartin' -Because 'made from the logon name'
                $Dialog.newFullNameTextBox.Text = 'Zoe M.'
                $Dialog.newFirstNameTextBox.Text = 'Zoey'
                $Dialog.newFullNameTextBox.Text | Should -Be 'Zoe M.' -Because 'a name typed is kept'
                $Dialog.newFullNameTextBox.Text = 'Zoe Martin'
                $Dialog.newPasswordTextBox.Text = 'Kp7#Wq2@xyzQ'
                $Dialog.newConfirmTextBox.Text = 'other'
                Invoke-Click $Dialog.newOkButton
                $Dialog.newErrorTextBlock.Text | Should -Be 'The passwords do not match.'
                Invoke-Click $Dialog.newGenerateButton
                $Dialog.newPasswordTextBox.Text.Length | Should -BeGreaterOrEqual 16
                $Dialog.newPasswordTextBox.RevealPassword | Should -BeTrue
                $Dialog.newMustChangeCheckBox.IsChecked | Should -BeTrue
                Invoke-Click $Dialog.newOkButton
                Invoke-UiLoop -Until { -not $Ui.Console.NewObjectWindow }
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem.Name | Should -Be 'Zoe Martin' -Because 'the object made is selected'
                $Ui.objectStatusTextBlock.Text | Should -Be 'Object Zoe Martin has been created.'
                $User = $Directory.FindAccount('zmartin')
                $User.UserPrincipalName | Should -Be 'zmartin@corp.contoso.com'
                $User.GivenName | Should -Be 'Zoey'
                $User.IsDisabled | Should -BeFalse
                $User.PasswordLastSet | Should -BeNullOrEmpty -Because 'to change at the next logon'
            }
        }

        It 'Makes a group, a computer, a contact and an organizational unit from New of the menu of the list, and says a refusal in the window' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                $Make = {
                    param([string]$Container, $Item, [hashtable]$Values, [string[]]$Check)
                    & $Ui.OpenContainer $Container
                    Wait-ObjectList $Ui
                    Invoke-Click $Item
                    $Dialog = $Ui.Console.NewObjectWindow.Tag.Ui
                    foreach ($Name in $Values.Keys) { if ($Values[$Name] -is [bool]) { $Dialog[$Name].IsChecked = $Values[$Name] } else { $Dialog[$Name].Text = $Values[$Name] } }
                    foreach ($Name in $Check) { $Dialog[$Name].IsChecked = $true }
                    $Dialog
                }
                $Dialog = & $Make 'OU=Groups,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com' $Ui.objectNewGroupMenuItem @{ newGroupNameTextBox = 'GU-Paris-Print' } @('newScopeUniversalRadio', 'newTypeDistributionRadio')
                $Dialog.newGroupSamTextBox.Text | Should -Be 'GU-Paris-Print'
                Invoke-Click $Dialog.newOkButton
                Wait-ObjectList $Ui
                $Group = @($Directory.GetObjects('OU=Groups,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com', $false) | Where-Object Name -EQ 'GU-Paris-Print')[0]
                $Group.Scope | Should -Be ([OADUCGroupScope]::Universal)
                $Group.IsSecurity | Should -BeFalse
                $Ui.objectGrid.SelectedItem.Type | Should -Be 'Distribution Group - Universal'

                $Dialog = & $Make 'OU=Workstations,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com' $Ui.objectNewComputerMenuItem @{ newComputerNameTextBox = 'par-ws-003' }
                $Dialog.newComputerSamTextBox.Text | Should -Be 'PAR-WS-003'
                Invoke-Click $Dialog.newOkButton
                Wait-ObjectList $Ui
                $Directory.FindAccount('PAR-WS-003$').Name | Should -Be 'par-ws-003'

                $Dialog = & $Make $Paris $Ui.objectNewContactMenuItem @{ newContactFirstTextBox = 'Ann'; newContactLastTextBox = 'Lee' }
                $Dialog.newContactFullTextBox.Text | Should -Be 'Ann Lee'
                $Dialog.newContactDisplayTextBox.Text | Should -Be 'Ann Lee'
                Invoke-Click $Dialog.newOkButton
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem.Type | Should -Be 'Contact'

                $Dialog = & $Make 'OU=Sites,DC=corp,DC=contoso,DC=com' $Ui.objectNewUnitMenuItem @{ newUnitNameTextBox = 'Lyon' }
                $Dialog.newUnitProtectCheckBox.IsChecked | Should -BeTrue
                Invoke-Click $Dialog.newOkButton
                $Dialog.newErrorTextBlock.Text | Should -BeLike "*An object named 'Lyon' already exists*"
                $Ui.Console.NewObjectWindow | Should -Not -BeNullOrEmpty -Because 'a refusal keeps the window open'
                $Dialog.newUnitNameTextBox.Text = 'Bordeaux'
                Invoke-Click $Dialog.newOkButton
                Wait-ObjectList $Ui
                $Ui.Console.NewObjectWindow | Should -BeNullOrEmpty
                $Sites = @(@($Ui.domainTreeView.ItemsSource)[0].Children | Where-Object Header -EQ 'Sites')[0]
                @($Sites.Children.Header) | Should -Be @('Bordeaux', 'Lyon', 'Paris') -Because 'the tree read again'
                @($Ui.objectGrid.ItemsSource.Name) | Should -Contain 'Bordeaux'
            }
        }

        It 'Makes nothing for the results of a search, nor in a directory read only' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                Wait-ObjectList $Ui
                $Ui.searchTextBox.Text = 'martin'
                & $Ui.Search
                Invoke-UiLoop -Until { $Ui.Console.Search -and $Ui.Console.Search.Done }
                & $Ui.UpdateObjectMenu | Should -BeFalse -Because 'without a row, nothing to show: the menu does not open'
                $Ui.objectNewMenuItem.IsVisible | Should -BeFalse -Because 'the objects found are in several containers'
                & $Ui.ShowNewObject -Kind User -Container $null
                $Ui.Console.NewObjectWindow | Should -BeNullOrEmpty
                $Ui.objectStatusTextBlock.Text | Should -Be 'Select the container to create the object in, in the tree.'
            }
            $Directory.IsReadOnly = $true
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                Wait-ObjectList $Ui
                & $Ui.UpdateTreeMenu | Should -BeTrue -Because 'Properties'
                $Ui.treeNewMenuItem.IsVisible | Should -BeFalse
                $Ui.treeDeleteMenuItem.IsVisible | Should -BeFalse
                & $Ui.ShowNewObject -Kind Group -Container $Directory.Domain
                $Ui.Console.NewObjectWindow | Should -BeNullOrEmpty
            }
        }

        It 'Shows in the menu of the tree New for the container right-clicked (the classes it may hold), Move, Delete and Rename but for the domain' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                Wait-ObjectList $Ui
                & $Ui.UpdateTreeMenu | Should -BeTrue
                $Ui.treeNewMenuItem.IsVisible | Should -BeTrue
                $Ui.treeMoveMenuItem.IsVisible | Should -BeFalse -Because 'the domain is not moved'
                $Ui.treeDeleteMenuItem.IsVisible | Should -BeFalse
                $Ui.treeChangeSeparator.IsVisible | Should -BeFalse -Because 'nothing between New and Properties'
                $Ui.treePropertiesSeparator.IsVisible | Should -BeTrue
                $Groups = "OU=Groups,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com"
                $Ui.domainTreeView.SelectedItem = Find-OADUCTreeNode -Root $Ui.Console.Tree -DistinguishedName $Groups
                Wait-ObjectList $Ui
                $Directory.FindContainer($Groups).CreatableClasses = @('group', 'contact')
                & $Ui.UpdateTreeMenu | Should -BeTrue
                @(foreach ($Name in 'User', 'Group', 'Computer', 'Contact', 'Unit') { if ($Ui["treeNew$($Name)MenuItem"].IsVisible) { $Name } }) | Should -Be @('Group', 'Contact') -Because 'what the account may create there'
                $Ui.treeMoveMenuItem.IsVisible | Should -BeTrue
                $Ui.treeChangeSeparator.IsVisible | Should -BeTrue
                Invoke-Click $Ui.treeNewContactMenuItem
                $Ui.Console.NewObjectWindow.Tag.Container | Should -Be $Groups -Because 'made in the container right-clicked'
                $Ui.Console.NewObjectWindow.Close()
                $Directory.FindContainer('CN=Builtin,DC=corp,DC=contoso,DC=com').CreatableClasses = @()
                $Ui.domainTreeView.SelectedItem = Find-OADUCTreeNode -Root $Ui.Console.Tree -DistinguishedName 'CN=Builtin,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                & $Ui.UpdateTreeMenu | Should -BeTrue
                $Ui.treeNewMenuItem.IsVisible | Should -BeFalse
                $Ui.treeDeleteMenuItem.IsVisible | Should -BeFalse -Because 'the builtin domain is not deleted'
                $Ui.treePropertiesMenuItem.IsVisible | Should -BeTrue
            }
        }

        It 'Deletes from the menu of the list: to confirm, again for a container that holds objects, the protection cleared first when asked' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $null = $Directory.NewOrganizationalUnit('OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com', 'Kept', '', $true)
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                $Select = { param([string]$Name) $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ $Name)[0] }
                & $Ui.OpenContainer $Paris
                Wait-ObjectList $Ui
                & $Select 'Bob Durand'
                & $Ui.UpdateObjectMenu | Should -BeTrue
                $Ui.objectDeleteMenuItem.IsVisible | Should -BeTrue
                Invoke-Click $Ui.objectDeleteMenuItem
                $Dialog = $Ui.Console.ActionWindow.Tag.Ui
                $Dialog.actionMessageTextBlock.Text | Should -Be "Are you sure you want to delete the object 'Bob Durand' (User)?"
                $Dialog.actionOkButton.Content | Should -Be 'Yes'
                $Dialog.actionCancelButton.Content | Should -Be 'No'
                Invoke-Click $Dialog.actionOkButton
                Wait-ObjectList $Ui
                @($Ui.objectGrid.ItemsSource.Name) | Should -Not -Contain 'Bob Durand'
                $Ui.objectStatusTextBlock.Text | Should -Be 'Object Bob Durand has been deleted.'

                & $Ui.OpenContainer 'OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                & $Select 'Groups'
                Invoke-Click $Ui.objectDeleteMenuItem
                Invoke-Click $Ui.Console.ActionWindow.Tag.Ui.actionOkButton
                $Ui.Console.ActionWindow.Tag.Ui.actionMessageTextBlock.Text | Should -Be 'Object Groups contains other objects. Are you sure you want to delete object Groups and all of the objects it contains?'
                Invoke-Click $Ui.Console.ActionWindow.Tag.Ui.actionOkButton
                Wait-ObjectList $Ui
                @($Ui.objectGrid.ItemsSource.Name) | Should -Not -Contain 'Groups'
                $Directory.FindContainer('OU=Groups,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com') | Should -BeNullOrEmpty

                & $Select 'Kept'
                Invoke-Click $Ui.objectDeleteMenuItem
                $Ui.Console.ActionWindow.Tag.Ui.actionMessageTextBlock.Text | Should -Be 'Kept is protected from accidental deletion. Clear its protection and delete it?'
                Invoke-Click $Ui.Console.ActionWindow.Tag.Ui.actionOkButton
                $Ui.Console.ActionWindow.Tag.Ui.actionMessageTextBlock.Text | Should -Be "Are you sure you want to delete the object 'Kept' (Organizational unit)?"
                Invoke-Click $Ui.Console.ActionWindow.Tag.Ui.actionOkButton
                Wait-ObjectList $Ui
                @($Ui.objectGrid.ItemsSource.Name) | Should -Not -Contain 'Kept'
            }
        }

        It 'Renames and moves from the menus: the name typed, a refusal said, the container chosen in the tree, the container listed following' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer $Paris
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Alice Martin')[0]
                Invoke-Click $Ui.objectRenameMenuItem
                $Dialog = $Ui.Console.ActionWindow.Tag.Ui
                $Ui.Console.ActionWindow.Title | Should -Be 'Rename'
                $Dialog.actionNameTextBox.Text | Should -Be 'Alice Martin'
                $Dialog.actionNameTextBox.Text = 'Bob Durand'
                Invoke-Click $Dialog.actionOkButton
                $Dialog.actionErrorTextBlock.Text | Should -BeLike "*An object named 'Bob Durand' already exists*"
                $Dialog.actionNameTextBox.Text = 'Alice Dupont'
                Invoke-Click $Dialog.actionOkButton
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem.Name | Should -Be 'Alice Dupont'
                $Ui.objectStatusTextBlock.Text | Should -Be 'Object Alice Dupont has been renamed.'

                $Workstations = 'OU=Workstations,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
                $Ui.domainTreeView.SelectedItem = Find-OADUCTreeNode -Root $Ui.Console.Tree -DistinguishedName $Workstations
                Wait-ObjectList $Ui
                Invoke-Click $Ui.treeMoveMenuItem
                $Dialog = $Ui.Console.ActionWindow.Tag.Ui
                $Dialog.actionTreeView.SelectedItem = $null
                Invoke-Click $Dialog.actionOkButton
                $Dialog.actionErrorTextBlock.Text | Should -Be 'Select the container to move it to.'
                $Dialog.actionTreeView.SelectedItem = Find-OADUCTreeNode -Root @($Dialog.actionTreeView.ItemsSource)[0] -DistinguishedName 'OU=Servers,DC=corp,DC=contoso,DC=com'
                Invoke-Click $Dialog.actionOkButton
                Wait-ObjectList $Ui
                $Ui.containerPathTextBlock.Text | Should -Be 'OU=Workstations,OU=Servers,DC=corp,DC=contoso,DC=com' -Because 'the container moved is followed'
                $Ui.objectStatusTextBlock.Text | Should -Be 'Object Workstations has been moved.'
            }
        }

        It 'Adds the objects of the rows selected to the groups chosen from Add to a group, and says a refusal in the window' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Share = 'CN=GL-Paris-Share-RW,OU=Groups,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer $Paris
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItems.Clear()
                foreach ($Name in 'Bob Durand', 'Claire Petit') { $Ui.objectGrid.SelectedItems.Add(@($Ui.objectGrid.ItemsSource | Where-Object Name -EQ $Name)[0]) }
                & $Ui.UpdateObjectMenu | Should -BeTrue
                $Ui.objectAddToGroupMenuItem.IsVisible | Should -BeTrue
                Invoke-Click $Ui.objectAddToGroupMenuItem
                $Select = $Ui.Console.SelectWindow
                $Select.Title | Should -Be 'Select Groups'
                $Select.Owner | Should -Be $Ui.Window
                $Dialog = $Select.Tag.Ui
                $Dialog.selectMessageTextBlock.Text | Should -Be 'The groups to add Bob Durand, Claire Petit to:'
                @($Dialog.selectGrid.ItemsSource | Where-Object { $_.Item -isnot [OADUCGroup] }) | Should -BeNullOrEmpty -Because 'groups only'
                $Dialog.selectSearchTextBox.Text = 'GL-Paris'
                Invoke-OADUCSelectObjectFind -State $Select.Tag
                @($Dialog.selectGrid.ItemsSource.Name) | Should -Be @('GL-Paris-Share-RW')
                Invoke-Click $Dialog.selectOkButton
                $Dialog.selectStatusTextBlock.Text | Should -Be 'Select one or more objects in the list.'
                $Dialog.selectGrid.SelectedItems.Add(@($Dialog.selectGrid.ItemsSource)[0])
                Invoke-Click $Dialog.selectOkButton
                Invoke-UiLoop -Until { -not $Ui.Console.SelectWindow }
                $Ui.objectStatusTextBlock.Text | Should -Be 'The Add to Group operation was successfully completed.'
                $Directory.FindObject('bdurand').MemberOf | Should -Contain $Share
                $Directory.FindObject('cpetit').MemberOf | Should -Contain $Share

                & $Ui.OpenContainer 'OU=Groups,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'GL-Paris-Share-RW')[0]
                & $Ui.ShowAddToGroup
                $Dialog = $Ui.Console.SelectWindow.Tag.Ui
                $Dialog.selectSearchTextBox.Text = 'Domain Admins'
                Invoke-OADUCSelectObjectFind -State $Ui.Console.SelectWindow.Tag
                $Dialog.selectGrid.SelectedItems.Add(@($Dialog.selectGrid.ItemsSource)[0])
                Invoke-Click $Dialog.selectOkButton
                $Dialog.selectStatusTextBlock.Text | Should -BeLike '*a global group holds users, computers and global groups*'
                $Ui.Console.SelectWindow | Should -Not -BeNullOrEmpty -Because 'a refusal keeps the window open'
            }
        }

        It 'Adds and removes members in the pages Members and Member Of of the properties, never the primary group' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer 'OU=Groups,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'GL-Paris-Share-RW')[0]
                $State = $Ui.Console.PropertyWindows[0].Tag
                @($State.Lists.Keys | Sort-Object) | Should -Be @('Member Of', 'Members')
                $Members = $State.Lists['Members']
                @($Members.Grid.ItemsSource.Name) | Should -Be @('Alice Martin')
                Invoke-Click $Members.Add
                $Select = $State.SelectWindow.Tag
                $State.SelectWindow.Title | Should -Be 'Select Users, Contacts, Computers, or Groups'
                $Select.Ui.selectSearchTextBox.Text = 'bob'
                Invoke-OADUCSelectObjectFind -State $Select
                $Select.Ui.selectGrid.SelectedItems.Add(@($Select.Ui.selectGrid.ItemsSource)[0])
                Invoke-Click $Select.Ui.selectOkButton
                @($Members.Grid.ItemsSource.Name) | Should -Be @('Alice Martin', 'Bob Durand') -Because 'the page read again'
                Invoke-Click $Members.Remove
                $State.Ui.propertiesErrorTextBlock.Text | Should -Be 'Select one or more objects in the list.'
                $Members.Grid.SelectedItems.Add(@($Members.Grid.ItemsSource | Where-Object Name -EQ 'Alice Martin')[0])
                Invoke-Click $Members.Remove
                $State.ActionWindow.Tag.Ui.actionMessageTextBlock.Text | Should -Be 'Do you want to remove the selected member(s) from the group GL-Paris-Share-RW?'
                Invoke-Click $State.ActionWindow.Tag.Ui.actionOkButton
                @($Members.Grid.ItemsSource.Name) | Should -Be @('Bob Durand')
                $Directory.FindObject('amartin').MemberOf | Should -Not -Contain 'CN=GL-Paris-Share-RW,OU=Groups,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'

                & $Ui.OpenContainer $Paris
                Wait-ObjectList $Ui
                & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Bob Durand')[0]
                $State = @($Ui.Console.PropertyWindows | Where-Object { $_.Tag.Name -eq 'Bob Durand' })[0].Tag
                $MemberOf = $State.Lists['Member Of']
                $MemberOf.Grid.SelectedItems.Add(@($MemberOf.Grid.ItemsSource | Where-Object IsPrimary)[0])
                Invoke-Click $MemberOf.Remove
                $State.Ui.propertiesErrorTextBlock.Text | Should -Be 'The primary group cannot be removed: set another primary group first.'
                Invoke-Click $MemberOf.Add
                $Select = $State.SelectWindow.Tag
                $Select.Ui.selectSearchTextBox.Text = 'Paris - All'
                Invoke-OADUCSelectObjectFind -State $Select
                $Select.Ui.selectGrid.SelectedItems.Add(@($Select.Ui.selectGrid.ItemsSource)[0])
                Invoke-Click $Select.Ui.selectOkButton
                @($MemberOf.Grid.ItemsSource.Name) | Should -Contain 'Paris - All'
                $MemberOf.Note.Text | Should -Be 'Primary group: Domain Users'
            }
            $Directory.IsReadOnly = $true
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer $Paris
                Wait-ObjectList $Ui
                & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Bob Durand')[0]
                $Ui.Console.PropertyWindows[0].Tag.Lists.Count | Should -Be 0 -Because 'nothing is changed in a directory read only'
            }
        }

        It 'Shows the resultant password settings of a user or a group from the menu of the list, its groups as they are now' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Directory.IsReadOnly = $true
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer 'OU=Admin Accounts,OU=Tier 0,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Alice Martin (T0)')[0]
                & $Ui.UpdateObjectMenu | Should -BeTrue
                $Ui.objectResultantPasswordMenuItem.IsVisible | Should -BeTrue -Because 'it reads only: a directory read only shows it'
                Invoke-Click $Ui.objectResultantPasswordMenuItem
                $Resultant = $Ui.Console.ResultantWindows[0]
                $Resultant.Title | Should -Be 'Resultant Password Settings: Alice Martin (T0)'
                $Resultant.Owner | Should -Be $Ui.Window
                $Resultant.Tag.Ui.resultTitleTextBlock.Text | Should -Be 'Alice Martin (T0) (User)'
                $Resultant.Tag.Ui.appliedNameTextBlock.Text | Should -Be 'PSO - Tier 0 Admins'
                @($Resultant.Tag.Ui.candidatesList.ItemsSource.Status) | Should -Be @('Applies', 'Not applied')
                @($Resultant.Tag.Ui.resultSettingsList.ItemsSource | Where-Object Key -EQ 'Minimum password length')[0].Value | Should -Be '20 characters'
                Invoke-Click $Resultant.Tag.Ui.resultantCloseButton
                $Ui.Console.ResultantWindows.Count | Should -Be 0

                & $Ui.OpenContainer 'OU=Workstations,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource)[0]
                $null = & $Ui.UpdateObjectMenu
                $Ui.objectResultantPasswordMenuItem.IsVisible | Should -BeFalse -Because 'a PSO applies to users'
                & $Ui.OpenContainer $Paris
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItems.Clear()
                foreach ($Name in 'Bob Durand', 'Claire Petit') { $Ui.objectGrid.SelectedItems.Add(@($Ui.objectGrid.ItemsSource | Where-Object Name -EQ $Name)[0]) }
                $null = & $Ui.UpdateObjectMenu
                $Ui.objectResultantPasswordMenuItem.IsVisible | Should -BeFalse -Because 'one account at a time'
            }
            $Directory.IsReadOnly = $false
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer $Paris
                Wait-ObjectList $Ui
                $Bob = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Bob Durand')[0]
                & $Ui.ShowResultantPassword $Bob
                @($Ui.Console.ResultantWindows)[-1].Tag.Ui.appliedNameTextBlock.Text | Should -Be 'Default domain password policy'
                $null = $Directory.AddGroupMember($Directory.FindObject('GG-Tier0-Admins'), @($Directory.FindObject('bdurand')))
                & $Ui.ShowResultantPassword $Bob
                @($Ui.Console.ResultantWindows)[-1].Tag.Ui.appliedNameTextBlock.Text | Should -Be 'PSO - Tier 0 Admins' -Because 'its groups as the directory has them now'
                $Ui.Console.ResultantWindows.Count | Should -Be 2 -Because 'several can be open, as the properties'
                & $Ui.OpenContainer 'OU=Groups,OU=Tier 0,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'GG-Tier0-Admins')[0]
                $null = & $Ui.UpdateObjectMenu
                $Ui.objectResultantPasswordMenuItem.IsVisible | Should -BeTrue
                Invoke-Click $Ui.objectResultantPasswordMenuItem
                @($Ui.Console.ResultantWindows)[-1].Tag.Ui.appliedCaptionTextBlock.Text | Should -Be 'Password settings its members get through this group'
            }
        }

        It 'Protects an object from accidental deletion, or no longer, from the page Object of its properties; a refusal clears it back' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Staging = 'OU=Staging,DC=corp,DC=contoso,DC=com'
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer 'DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Staging')[0] 'Object'
                $State = $Ui.Console.PropertyWindows[0].Tag
                (Get-OADUCAvaloniaControl $State.Window 'propertyTabs').SelectedItem.Header | Should -Be 'Object'
                $Box = $State.Protection
                $Box.Content | Should -Be 'Protect object from accidental deletion'
                $Box.IsChecked | Should -BeFalse
                $Box.IsHitTestVisible | Should -BeTrue -Because 'it can be changed'
                $Box.IsChecked = $true
                $Directory.TestDeletionProtection($Directory.FindObject($Staging)) | Should -BeTrue
                $Box.IsChecked = $false
                $Directory.TestDeletionProtection($Directory.FindObject($Staging)) | Should -BeFalse
                $State.Ui.propertiesErrorTextBlock.IsVisible | Should -BeFalse
                # Refused (the directory became read only): cleared back, said.
                $Directory.IsReadOnly = $true
                $Box.IsChecked = $true
                $Box.IsChecked | Should -BeFalse
                $State.Ui.propertiesErrorTextBlock.Text | Should -BeLike 'The protection of Staging from accidental deletion cannot be changed: *'
                $Directory.IsReadOnly = $false
            }
            $Directory.IsReadOnly = $true
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer 'DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Staging')[0]
                $Ui.Console.PropertyWindows[0].Tag.Protection | Should -BeNullOrEmpty -Because 'nothing is changed in a directory read only'
            }
        }

        It 'Greys what the account does not manage, or shows only what it manages, its changes not offered' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Directory.ManagerSids = Get-OADUCMemoryManagerSid -Directory $Directory -Principal 'GG-Paris-Helpdesk'
            $Domain = 'DC=corp,DC=contoso,DC=com'
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                $Ui.subtitleTextBlock.Text | Should -BeLike '* - what it does not manage is greyed'
                $Root = @($Ui.domainTreeView.ItemsSource)[0]
                $Root.Opacity | Should -BeLessThan 1
                @($Root.Children | Where-Object Header -EQ 'Sites')[0].Opacity | Should -BeLessThan 1
                @($Root.Children.Header) | Should -Contain 'Tier 0' -Because 'every account sees the whole domain'
                & $Ui.OpenContainer "OU=Paris,OU=Sites,$Domain"
                Wait-ObjectList $Ui
                @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Users')[0].Opacity | Should -Be 1
                @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Groups')[0].Opacity | Should -BeLessThan 1
                & $Ui.OpenContainer "OU=Groups,OU=Paris,OU=Sites,$Domain"
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'GL-Paris-Share-RW')[0]
                $Ui.objectGrid.SelectedItem.Opacity | Should -BeLessThan 1
                & $Ui.UpdateObjectMenu | Should -BeTrue
                $Ui.objectPropertiesMenuItem.IsVisible | Should -BeTrue -Because 'it reads it'
                foreach ($Item in 'objectMoveMenuItem', 'objectDeleteMenuItem', 'objectRenameMenuItem', 'objectAddToGroupMenuItem') { $Ui[$Item].IsVisible | Should -BeFalse -Because "$Item changes what it does not manage" }
                & $Ui.OpenContainer "OU=Users,OU=Paris,OU=Sites,$Domain"
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Alice Martin')[0]
                $null = & $Ui.UpdateObjectMenu
                $Ui.objectResetPasswordMenuItem.IsVisible | Should -BeTrue -Because 'its password is delegated'
                foreach ($Item in 'objectMoveMenuItem', 'objectDeleteMenuItem', 'objectRenameMenuItem') { $Ui[$Item].IsVisible | Should -BeFalse -Because "$Item, the helpdesk deletes nor renames its users" }
                & $Ui.OpenContainer "OU=Paris,OU=Sites,$Domain"
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Users')[0]
                $null = & $Ui.UpdateObjectMenu
                foreach ($Item in 'objectDelegateMenuItem', 'objectDelegateRoleMenuItem', 'objectMoveMenuItem', 'objectDeleteMenuItem', 'objectRenameMenuItem') {
                    $Ui[$Item].IsVisible | Should -BeFalse -Because "$Item, it manages the unit but may not change its permissions, delete it nor rename it"
                }
            }
            Mock Use-OADUCDomainConfiguration { }
            $Before = $script:OADUCConfigurationState.Override
            $script:OADUCConfigurationState.Override = @{ View = @{ ShowUnmanaged = $false } }
            try {
                Start-OADUCUsersWindow -Directory $Directory -OnShown {
                    param($Ui)
                    $Ui.subtitleTextBlock.Text | Should -BeLike '* - only what it manages is shown'
                    $Root = @($Ui.domainTreeView.ItemsSource)[0]
                    @($Root.Children.Header) | Should -Be @('Sites')
                    & $Ui.OpenContainer "OU=Paris,OU=Sites,$Domain"
                    Wait-ObjectList $Ui
                    @($Ui.objectGrid.ItemsSource.Name) | Should -Be @('Users', 'Workstations')
                }
            } finally { $script:OADUCConfigurationState.Override = $Before }
        }

        It 'Hides what the account does not manage with What I manage, kept for the next start, or as the domain imposes it on its groups' {
            $SettingsBefore = $env:OADUC_SETTINGS_PATH
            $env:OADUC_SETTINGS_PATH = Join-Path $TestDrive "settings-$([guid]::NewGuid()).json"
            try {
                Start-OADUCUsersWindow -Directory (Import-OADUCDirectory -Path $SamplePath) -OnShown {
                    param($Ui)
                    $Ui.managedToggleButton.IsVisible | Should -BeFalse -Because 'an administrator of the domain manages it all'
                }
                # What the account manages is read once for a directory: its groups given first.
                $Directory = Import-OADUCDirectory -Path $SamplePath
                $Directory.ManagerSids = Get-OADUCMemoryManagerSid -Directory $Directory -Principal 'GG-Paris-Helpdesk'
                Start-OADUCUsersWindow -Directory $Directory -OnShown {
                    param($Ui)
                    @($Ui.managedToggleButton.IsVisible, $Ui.managedToggleButton.IsEnabled, $Ui.managedToggleButton.IsChecked) | Should -Be @($true, $true, $false)
                    @(@($Ui.domainTreeView.ItemsSource)[0].Children.Header) | Should -Contain 'Tier 0'
                    $Ui.managedToggleButton.IsChecked = $true
                    $Ui.subtitleTextBlock.Text | Should -BeLike '* - only what it manages is shown'
                    @(@($Ui.domainTreeView.ItemsSource)[0].Children.Header) | Should -Be @('Sites')
                }
                (Get-OADUCUserSetting).ManagedOnly | Should -BeTrue
                Start-OADUCUsersWindow -Directory $Directory -OnShown {
                    param($Ui)
                    $Ui.managedToggleButton.IsChecked | Should -BeTrue -Because 'kept for the next start'
                    @(@($Ui.domainTreeView.ItemsSource)[0].Children.Header) | Should -Be @('Sites')
                    $Ui.managedToggleButton.IsChecked = $false
                    $Ui.subtitleTextBlock.Text | Should -BeLike '* - what it does not manage is greyed'
                    @(@($Ui.domainTreeView.ItemsSource)[0].Children.Header) | Should -Contain 'Tier 0'
                }
                (Get-OADUCUserSetting).ManagedOnly | Should -BeFalse
                Mock Use-OADUCDomainConfiguration { }
                $Before = $script:OADUCConfigurationState.Override
                try {
                    $script:OADUCConfigurationState.Override = @{ View = @{ HideUnmanagedFor = 'GG-Unknown, GG-Paris-Helpdesk' } }
                    Start-OADUCUsersWindow -Directory $Directory -OnShown {
                        param($Ui)
                        @($Ui.managedToggleButton.IsChecked, $Ui.managedToggleButton.IsEnabled) | Should -Be @($true, $false) -Because 'the domain imposes it on the members of its groups'
                        [Avalonia.Controls.ToolTip]::GetTip($Ui.managedToggleButton) | Should -Be 'The configuration of the domain shows you only what you manage'
                        @(@($Ui.domainTreeView.ItemsSource)[0].Children.Header) | Should -Be @('Sites')
                    }
                    $script:OADUCConfigurationState.Override = @{ View = @{ HideUnmanagedFor = 'GG-Tier0-Admins' } }
                    Start-OADUCUsersWindow -Directory $Directory -OnShown {
                        param($Ui)
                        @($Ui.managedToggleButton.IsChecked, $Ui.managedToggleButton.IsEnabled) | Should -Be @($false, $true) -Because 'the account is not a member of the group'
                        @(@($Ui.domainTreeView.ItemsSource)[0].Children.Header) | Should -Contain 'Tier 0'
                    }
                } finally { $script:OADUCConfigurationState.Override = $Before }
            } finally { $env:OADUC_SETTINGS_PATH = $SettingsBefore }
        }

        It 'Delegates the control of a container from the menus of the tree and of the list: the users or groups, the tasks' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Domain = 'DC=corp,DC=contoso,DC=com'
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer "OU=Lyon,OU=Sites,$Domain"
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Users')[0]
                $null = & $Ui.UpdateObjectMenu
                $Ui.objectDelegateMenuItem.IsVisible | Should -BeTrue
                $null = & $Ui.UpdateTreeMenu
                $Ui.treeDelegateMenuItem.IsVisible | Should -BeTrue -Because 'the container selected in the tree'
                Invoke-Click $Ui.objectDelegateMenuItem
                $Window = $Ui.Console.DelegationWindow
                $Window.Owner | Should -Be $Ui.Window
                $Window.Title | Should -Be 'Delegation of Control: Users'
                $State = $Window.Tag
                $State.Ui.delegationMessageTextBlock.Text | Should -Be 'Delegate the control of the objects in corp.contoso.com/Sites/Lyon/Users to the users or groups below, for the roles and tasks checked.'
                @($State.Tasks.Keys) | Should -Contain 'ReadLapsPasswords' -Because 'the schema of the sample has LAPS'
                Invoke-Click $State.Ui.delegationOkButton
                $State.Ui.delegationErrorTextBlock.Text | Should -Be 'Check at least one role or task.'
                $State.Tasks['ResetUserPasswords'].IsChecked = $true
                $State.Tasks['UnlockUsers'].IsChecked = $true
                Invoke-Click $State.Ui.delegationOkButton
                $State.Ui.delegationErrorTextBlock.Text | Should -Be 'Add the users or groups to delegate the control to.'
                Invoke-Click $State.Ui.delegationAddButton
                $Select = $State.SelectWindow.Tag
                $Select.Ui.selectSearchTextBox.Text = 'GG-Paris'
                Invoke-OADUCSelectObjectFind -State $Select
                $Select.Ui.selectGrid.SelectedItems.Add(@($Select.Ui.selectGrid.ItemsSource)[0])
                Invoke-Click $Select.Ui.selectOkButton
                @($State.Ui.delegationPrincipalList.ItemsSource) | Should -Be @('CORP\GG-Paris-Helpdesk')
                Invoke-Click $State.Ui.delegationOkButton
                $State.Done | Should -BeTrue
                # The shields read again: the container listed again, then the list says it.
                Wait-ObjectList $Ui
                $Ui.objectStatusTextBlock.Text | Should -Be 'The control of Users is delegated.'
                @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Users')[0].HasDelegation | Should -BeTrue
                @(Get-OADUCDelegation -Directory $Directory -Identity "OU=Users,OU=Lyon,OU=Sites,$Domain").Task | Should -Be @('ResetUserPasswords', 'UnlockUsers')

                # Not for an object, nor the builtin domain.
                & $Ui.OpenContainer "OU=Users,OU=Paris,OU=Sites,$Domain"
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Alice Martin')[0]
                $null = & $Ui.UpdateObjectMenu
                $Ui.objectDelegateMenuItem.IsVisible | Should -BeFalse
                & $Ui.OpenContainer $Domain
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Builtin')[0]
                $null = & $Ui.UpdateObjectMenu
                $Ui.objectDelegateMenuItem.IsVisible | Should -BeFalse
            }
            $Directory.IsReadOnly = $true
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer "OU=Lyon,OU=Sites,$Domain"
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Users')[0]
                $null = & $Ui.UpdateObjectMenu
                $Ui.objectDelegateMenuItem.IsVisible | Should -BeFalse -Because 'nothing is changed in a directory read only'
            }
        }

        It 'Delegates a role of the domain from the menus of the tree and of the list, the role checked in the window' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Domain = 'DC=corp,DC=contoso,DC=com'
            # No role yet: said in the menu.
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer "OU=Lyon,OU=Sites,$Domain"
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Users')[0]
                $null = & $Ui.UpdateObjectMenu
                $Ui.objectDelegateRoleMenuItem.IsVisible | Should -BeTrue
                $Items = @($Ui.objectDelegateRoleMenuItem.Items)
                $Items.Count | Should -Be 1
                $Items[0].Header | Should -Be 'No role is defined in the domain: Delegation and Roles defines them.'
                $Items[0].IsEnabled | Should -BeFalse
            }
            New-OADUCDelegationRole -Directory $Directory -Name 'Helpdesk' -Description 'Passwords and lockouts' -Task ResetUserPasswords, UnlockUsers
            New-OADUCDelegationRole -Directory $Directory -Name 'Readers' -Task ReadUsers
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer "OU=Lyon,OU=Sites,$Domain"
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Users')[0]
                $null = & $Ui.UpdateObjectMenu
                @($Ui.objectDelegateRoleMenuItem.Items.Header) | Should -Be @('Helpdesk', 'Readers')
                [Avalonia.Controls.ToolTip]::GetTip(@($Ui.objectDelegateRoleMenuItem.Items)[0]) | Should -Be 'Passwords and lockouts'
                Invoke-Click @($Ui.objectDelegateRoleMenuItem.Items)[0]
                $State = $Ui.Console.DelegationWindow.Tag
                $Ui.Console.DelegationWindow.Title | Should -Be 'Delegation of Control: Users'
                @($State.Roles.Keys | Where-Object { $State.Roles[$_].IsChecked }) | Should -Be @('Helpdesk')
                $State.Container.DistinguishedName | Should -Be "OU=Users,OU=Lyon,OU=Sites,$Domain"
                $Ui.Console.DelegationWindow.Close()
                # The tree: the container selected there.
                $null = & $Ui.UpdateTreeMenu
                @($Ui.treeDelegateRoleMenuItem.Items.Header) | Should -Be @('Helpdesk', 'Readers')
                Invoke-Click @($Ui.treeDelegateRoleMenuItem.Items)[1]
                $State = $Ui.Console.DelegationWindow.Tag
                $State.Container.DistinguishedName | Should -Be "OU=Lyon,OU=Sites,$Domain"
                @($State.Roles.Keys | Where-Object { $State.Roles[$_].IsChecked }) | Should -Be @('Readers')
                # Not for an object, nor the builtin domain.
                & $Ui.OpenContainer $Domain
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Builtin')[0]
                $null = & $Ui.UpdateObjectMenu
                $Ui.objectDelegateRoleMenuItem.IsVisible | Should -BeFalse
            }
            $Directory.IsReadOnly = $true
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer "OU=Lyon,OU=Sites,$Domain"
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Users')[0]
                $null = & $Ui.UpdateObjectMenu
                $Ui.objectDelegateRoleMenuItem.IsVisible | Should -BeFalse -Because 'nothing is changed in a directory read only'
            }
        }

        It 'Defines the roles of the domain in the window Delegation of Control, and delegates them' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Domain = 'DC=corp,DC=contoso,DC=com'
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer "OU=Lyon,OU=Sites,$Domain"
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Users')[0]
                $null = & $Ui.UpdateObjectMenu
                Invoke-Click $Ui.objectDelegateMenuItem
                $State = $Ui.Console.DelegationWindow.Tag
                $State.Roles.Count | Should -Be 0
                $State.Ui.delegationRoleTextBlock.Text | Should -Be 'No role yet: a right-click here creates one.'

                # New role...: a task and a permission of its own.
                Invoke-Click $State.NewRoleMenuItem
                $Editor = $State.RoleWindow.Tag
                $State.RoleWindow.Owner | Should -Be $State.Window
                $State.RoleWindow.Title | Should -Be 'New role'
                Invoke-Click $Editor.Ui.roleOkButton
                $Editor.Ui.roleErrorTextBlock.Text | Should -Be 'Type the name of the role.'
                $Editor.Ui.roleNameTextBox.Text = 'Helpdesk'
                Invoke-Click $Editor.Ui.roleOkButton
                $Editor.Ui.roleErrorTextBlock.Text | Should -Be 'Check at least one task or add a permission.'
                $Editor.Tasks['UnlockUsers'].IsChecked = $true
                Invoke-Click $Editor.AddMenuItem
                $Entry = $Editor.EntryWindow.Tag
                $Entry.Ui.entryPrincipalTextBox.IsVisible | Should -BeFalse -Because 'a role is given to the account it is granted to'
                $Entry.Ui.entryKindComboBox.SelectedIndex = 3
                $Entry.Ui.entryObjectBox.Text = 'Reset Password'
                $Entry.Ui.entryAppliesComboBox.SelectedItem = 'Descendant User objects'
                Invoke-Click $Entry.Ui.entryOkButton
                $Entry.Done | Should -BeTrue
                $Rows = @($Editor.Grid.ItemsSource)
                $Rows.Count | Should -Be 1
                $Rows[0].Type | Should -Be 'Allow'
                $Rows[0].Access | Should -Be 'Reset Password'
                $Rows[0].AppliesTo | Should -Be 'Descendant User objects'
                $Editor.Ui.roleDescriptionTextBox.Text = 'Passwords and unlocking'
                Invoke-Click $Editor.Ui.roleOkButton
                $Editor.Done | Should -BeTrue
                $Role = Get-OADUCDelegationRole -Directory $Directory -Name 'Helpdesk'
                $Role.Tasks | Should -Be @('UnlockUsers')
                $Role.Permissions[0].objectType | Should -Be 'Reset Password'
                $Role.Permissions[0].inheritedObjectType | Should -Be 'user'
                $Role.Permissions[0].Contains('principal') | Should -BeFalse
                @($State.Roles.Keys) | Should -Be @('Helpdesk')
                $State.Roles['Helpdesk'].Content | Should -Be 'Helpdesk - Passwords and unlocking'
                $State.Ui.delegationRoleTextBlock.Text | Should -Be 'A right-click on a role changes it; here, creates one.'

                # Edit role...: filled in; its permission edited; a name of another role refused.
                $Menu = @($State.Roles['Helpdesk'].ContextMenu.Items)
                @($Menu.Header) | Should -Be @('Edit role...', 'Delete role')
                Invoke-Click $Menu[0]
                $Editor = $State.RoleWindow.Tag
                $State.RoleWindow.Title | Should -Be 'Role: Helpdesk'
                $Editor.Ui.roleDescriptionTextBox.Text | Should -Be 'Passwords and unlocking'
                $Editor.Tasks['UnlockUsers'].IsChecked | Should -BeTrue
                $Editor.Grid.SelectedItems.Add(@($Editor.Grid.ItemsSource)[0])
                Invoke-Click $Editor.EditMenuItem
                $Entry = $Editor.EntryWindow.Tag
                $Entry.Ui.entryObjectBox.Text | Should -Be 'Reset Password'
                $Entry.Ui.entryAppliesComboBox.SelectedItem | Should -Be 'Descendant User objects'
                $Entry.Ui.entryAppliesComboBox.SelectedItem = 'Descendant InetOrgPerson objects'
                Invoke-Click $Entry.Ui.entryOkButton
                @($Editor.Grid.ItemsSource).Count | Should -Be 1 -Because 'the permission replaced'
                @($Editor.Grid.ItemsSource)[0].AppliesTo | Should -Be 'Descendant InetOrgPerson objects'
                $Editor.Tasks['ResetUserPasswords'].IsChecked = $true
                Invoke-Click $Editor.Ui.roleOkButton
                (Get-OADUCDelegationRole -Directory $Directory -Name 'Helpdesk').Tasks | Should -Be @('ResetUserPasswords', 'UnlockUsers')
                Invoke-Click $State.NewRoleMenuItem
                $Second = $State.RoleWindow.Tag
                $Second.Ui.roleNameTextBox.Text = 'helpdesk'
                $Second.Tasks['ReadUsers'].IsChecked = $true
                Invoke-Click $Second.Ui.roleOkButton
                $Second.Ui.roleErrorTextBlock.Text | Should -Be "The role 'helpdesk' is already defined."
                $Second.Ui.roleNameTextBox.Text = 'Readers'
                Invoke-Click $Second.Ui.roleOkButton
                @($State.Roles.Keys) | Should -Be @('Helpdesk', 'Readers')

                # Granted from the window, with a task.
                $State.Roles['Helpdesk'].IsChecked = $true
                $State.Tasks['ReadUsers'].IsChecked = $true
                $State.Principals.Add(@{ Name = 'CORP\GG-Paris-Helpdesk'; Sid = (Resolve-OADUCPrincipalSid -Directory $Directory -Principal 'GG-Paris-Helpdesk') })
                Invoke-Click $State.Ui.delegationOkButton
                $State.Done | Should -BeTrue
                $Assigned = @(Get-OADUCRoleAssignment -Directory $Directory -SearchBase "OU=Users,OU=Lyon,OU=Sites,$Domain")
                @($Assigned | ForEach-Object { "$($_.Role) $($_.State)" }) | Should -Be @('Helpdesk Granted', 'Readers Granted') -Because 'the task ReadUsers is the role Readers'
                $Assigned[0].Principal | Should -Be 'CORP\GG-Paris-Helpdesk'

                # Delete role, once confirmed: the entries stay.
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Users')[0]
                $null = & $Ui.UpdateObjectMenu
                Invoke-Click $Ui.objectDelegateMenuItem
                $State = $Ui.Console.DelegationWindow.Tag
                Invoke-Click @($State.Roles['Readers'].ContextMenu.Items)[1]
                $State.ActionWindow.Tag.Ui.actionMessageTextBlock.Text | Should -Be "Delete the role 'Readers' of the domain? The containers it was given on keep their entries."
                Invoke-Click $State.ActionWindow.Tag.Ui.actionOkButton
                @($State.Roles.Keys) | Should -Be @('Helpdesk')
                @(Get-OADUCDelegationRole -Directory $Directory).Name | Should -Be @('Helpdesk')
                @(Get-OADUCDelegation -Directory $Directory -Identity "OU=Users,OU=Lyon,OU=Sites,$Domain").Task | Should -Contain 'ReadUsers'
            }

            # Not for an account that is not an administrator of the domain: the roles only checked.
            $Directory.IsDomainAdministrator = $false
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer "OU=Lyon,OU=Sites,$Domain"
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Users')[0]
                $null = & $Ui.UpdateObjectMenu
                Invoke-Click $Ui.objectDelegateMenuItem
                $State = $Ui.Console.DelegationWindow.Tag
                $State.CanDefineRoles | Should -BeFalse
                @($State.Roles.Keys) | Should -Be @('Helpdesk')
                $State.Roles['Helpdesk'].ContextMenu | Should -BeNullOrEmpty
                $State.Ui.delegationRoleTextBlock.Text | Should -Be 'The roles of the domain, its administrators define them.'
            }
        }

        It 'Marks the containers that delegate with a shield, keeps only them with Delegated OUs, and shows what they delegate on their page Delegation' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Domain = 'DC=corp,DC=contoso,DC=com'
            $Workstations = "OU=Workstations,OU=Paris,OU=Sites,$Domain"
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                $Header = { param($Node) $Node.Header; foreach ($child in $Node.Children) { & $Header $child } }
                $Node = Find-OADUCTreeNode -Root $Ui.Console.Tree -DistinguishedName $Paris
                $Node.HasDelegation | Should -BeTrue
                $Node.DelegationBrush | Should -Be '#107C10'
                $Node.ToolTip | Should -Be ($Paris + [System.Environment]::NewLine + [System.Environment]::NewLine + 'Delegated to:' + [System.Environment]::NewLine +
                    'CORP\GG-Paris-Helpdesk: Reset user passwords and force password change at next logon; Unlock user accounts')
                (Find-OADUCTreeNode -Root $Ui.Console.Tree -DistinguishedName $Workstations).DelegationBrush | Should -Be '#CA5010' -Because 'partial'
                (Find-OADUCTreeNode -Root $Ui.Console.Tree -DistinguishedName "OU=Sites,$Domain").HasDelegation | Should -BeFalse
                & $Ui.OpenContainer "OU=Paris,OU=Sites,$Domain"
                Wait-ObjectList $Ui
                @($Ui.objectGrid.ItemsSource | Where-Object HasDelegation | ForEach-Object Name) | Should -Be @('Users', 'Workstations')
                @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Workstations')[0].ToolTip | Should -BeLike 'Delegated to:*(partial: 1 missing)'

                # Delegated OUs: the containers that delegate and the path to them, the selection kept.
                $All = @(& $Header $Ui.Console.Tree).Count
                $Ui.delegatedToggleButton.IsChecked = $true
                @(& $Header $Ui.Console.Tree) | Should -Be @('corp.contoso.com', 'Sites', 'Paris', 'Users', 'Workstations')
                $Ui.Console.Container.DistinguishedName | Should -Be "OU=Paris,OU=Sites,$Domain"
                $Ui.delegatedToggleButton.IsChecked = $false
                @(& $Header $Ui.Console.Tree).Count | Should -Be $All

                # The page Delegation of the workstations: the partial task granted again, then taken back.
                Wait-ObjectList $Ui
                & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Workstations')[0] 'Delegation'
                $Properties = @($Ui.Console.PropertyWindows)[-1]
                $Tabs = Get-OADUCAvaloniaControl $Properties 'propertyTabs'
                @($Tabs.Items.Header) | Should -Be @('General', 'Managed By', 'Object', 'Delegation', 'Attributes')
                $State = $Properties.Tag
                $Page = $State.Delegation
                $Page.Loaded | Should -BeTrue -Because 'the page shown first'
                @($Page.Grid.Columns.Header) | Should -Be @('Account', 'Granted', 'Kind', 'State')
                $Row = @($Page.Grid.ItemsSource)[0]
                "$($Row.Account) | $($Row.Granted) | $($Row.Kind) | $($Row.State)" | Should -Be 'CORP\GG-Paris-Helpdesk | Create, delete, and manage computer accounts | Task | Partial: 1 entry missing'
                $Page.Grid.SelectedItem = $Row
                Update-OADUCPropertiesDelegationMenu -State $State | Should -BeTrue
                @($Page.RepairMenuItem, $Page.RevokeMenuItem, $Page.DelegateMenuItem | ForEach-Object IsVisible) | Should -Be @($true, $true, $true)
                Invoke-Click $Page.RepairMenuItem
                @($Page.Grid.ItemsSource)[0].State | Should -Be 'Granted'
                (Find-OADUCTreeNode -Root $Ui.Console.Tree -DistinguishedName $Workstations).DelegationBrush | Should -Be '#107C10' -Because 'the console reads its shields again'
                $Page.Grid.SelectedItem = @($Page.Grid.ItemsSource)[0]
                $null = Update-OADUCPropertiesDelegationMenu -State $State
                $Page.RepairMenuItem.IsVisible | Should -BeFalse -Because 'nothing is missing'
                Invoke-Click $Page.RevokeMenuItem
                $Page.ActionWindow.Tag.Ui.actionMessageTextBlock.Text | Should -Be 'Take back Create, delete, and manage computer accounts from CORP\GG-Paris-Helpdesk on corp.contoso.com/Sites/Paris/Workstations? Its entries are removed from the container.'
                Invoke-Click $Page.ActionWindow.Tag.Ui.actionOkButton
                @($Page.Grid.ItemsSource).Count | Should -Be 0
                $Page.None.IsVisible | Should -BeTrue
                $Page.None.Text | Should -Be 'This container delegates nothing.'
                (Find-OADUCTreeNode -Root $Ui.Console.Tree -DistinguishedName $Workstations).HasDelegation | Should -BeFalse
                @(Get-OADUCDelegation -Directory $Directory -Identity $Workstations) | Should -BeNullOrEmpty

                # Delegate Control... from the page: the window of the delegation, owned by the properties.
                $null = Update-OADUCPropertiesDelegationMenu -State $State
                $Page.DelegateMenuItem.IsVisible | Should -BeTrue
                Invoke-Click $Page.DelegateMenuItem
                $Page.DelegationWindow.Owner | Should -Be $Properties
                $Page.DelegationWindow.Title | Should -Be 'Delegation of Control: Workstations'

                # A user has no page Delegation.
                & $Ui.OpenContainer $Paris
                Wait-ObjectList $Ui
                & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Alice Martin')[0]
                @((Get-OADUCAvaloniaControl @($Ui.Console.PropertyWindows)[-1] 'propertyTabs').Items.Header) | Should -Not -Contain 'Delegation'
            }
            # Read only: what it delegates shown, nothing changed.
            $Directory.IsReadOnly = $true
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer "OU=Paris,OU=Sites,$Domain"
                Wait-ObjectList $Ui
                & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Users')[0] 'Delegation'
                $State = @($Ui.Console.PropertyWindows)[-1].Tag
                @($State.Delegation.Grid.ItemsSource).Count | Should -Be 2 -Because 'a row for each task'
                $State.Delegation.Grid.SelectedItem = @($State.Delegation.Grid.ItemsSource)[0]
                Update-OADUCPropertiesDelegationMenu -State $State | Should -BeFalse
            }
        }

        It 'Speaks French in the shields, Delegated OUs and the page Delegation' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            try {
                Start-OADUCUsersWindow -Directory $Directory -Language 'fr-FR' -OnShown {
                    param($Ui)
                    (Find-OADUCTreeNode -Root $Ui.Console.Tree -DistinguishedName $Paris).ToolTip | Should -BeLike "*D`u{E9}l`u{E9}gu`u{E9} `u{E0} :*CORP\GG-Paris-Helpdesk : *"
                    @($Ui.delegatedToggleButton.Content.Children)[1].Text | Should -Be "OU d`u{E9}l`u{E9}gu`u{E9}es"
                    & $Ui.OpenContainer 'OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
                    Wait-ObjectList $Ui
                    & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Workstations')[0] 'Delegation'
                    $Properties = @($Ui.Console.PropertyWindows)[-1]
                    @((Get-OADUCAvaloniaControl $Properties 'propertyTabs').Items.Header) | Should -Contain "D`u{E9}l`u{E9}gation"
                    @($Properties.Tag.Delegation.Grid.ItemsSource)[0].Kind | Should -Be "T`u{E2}che"
                }
            } finally { $null = Set-OADUCLanguage -Language 'en-US' }
        }

        It 'Shows the permissions of an object on its Security page in the advanced view, and changes them from the menu of its list' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Domain = 'DC=corp,DC=contoso,DC=com'
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer "OU=Lyon,OU=Sites,$Domain"
                Wait-ObjectList $Ui
                $Users = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Users')[0]
                & $Ui.ShowProperties $Users
                @((Get-OADUCAvaloniaControl @($Ui.Console.PropertyWindows)[-1] 'propertyTabs').Items.Header) | Should -Not -Contain 'Security' -Because 'as Active Directory Users and Computers, in the advanced view only'
                $Ui.Console.Advanced = $true
                & $Ui.ShowProperties $Users 'Security'
                $State = @($Ui.Console.PropertyWindows)[-1].Tag
                (Get-OADUCAvaloniaControl $State.Window 'propertyTabs').SelectedItem.Header | Should -Be 'Security'
                $Security = $State.Security
                $Security.Loaded | Should -BeTrue -Because 'read when its page is shown'
                $Security.Owner.Text | Should -Be 'CORP\Domain Admins'
                $Security.Inheritance.Text | Should -Be 'The permissions of its container apply to it'
                $Rows = @($Security.Grid.ItemsSource)
                $Rows.Count | Should -BeGreaterThan 0
                @($Rows | Where-Object InheritedFrom -NE 'corp.contoso.com').Count | Should -Be 0 -Because 'they all come from the domain'
                @($Security.Grid.Columns.Header) | Should -Be @('Type', 'Principal', 'Access', 'Inherited from', 'Applies to')
                Update-OADUCPropertiesSecurityMenu -State $State | Should -BeTrue
                $Security.AddMenuItem.IsVisible | Should -BeTrue
                $Security.EditMenuItem.IsVisible | Should -BeFalse -Because 'no entry selected'
                $Security.OwnerMenuItem.IsVisible | Should -BeTrue
                $Security.DisableMenuItem.IsVisible | Should -BeTrue
                $Security.EnableMenuItem.IsVisible | Should -BeFalse
                $Security.Grid.SelectedItems.Add($Rows[0])
                $null = Update-OADUCPropertiesSecurityMenu -State $State
                $Security.EditMenuItem.IsVisible | Should -BeFalse -Because 'an inherited entry is changed on the container it comes from'
                $Security.RemoveMenuItem.IsVisible | Should -BeFalse

                # Add: an extended right for the users below.
                Invoke-Click $Security.AddMenuItem
                $Entry = $Security.EntryWindow.Tag
                $Security.EntryWindow.Title | Should -Be 'Permission Entry for Users'
                Invoke-Click $Entry.Ui.entryOkButton
                $Entry.Ui.entryErrorTextBlock.Text | Should -Be 'Type the account the permission is for, or select it.'
                $Entry.Ui.entryPrincipalTextBox.Text = 'GG-Paris-Helpdesk'
                $Entry.Ui.entryKindComboBox.SelectedIndex = 3
                $Entry.Ui.entryRightsPanel.IsEnabled | Should -BeFalse -Because 'the permissions of one extended right'
                $Entry.Ui.entryObjectBox.ItemsSource | Should -Contain 'Reset Password'
                $Entry.Ui.entryObjectBox.Text = 'Reset Password'
                $Entry.Ui.entryAppliesComboBox.SelectedItem = 'Descendant User objects'
                Invoke-Click $Entry.Ui.entryOkButton
                $Entry.Done | Should -BeTrue
                $Added = @($Security.Grid.ItemsSource | Where-Object Access -EQ 'Reset Password')
                $Added.Count | Should -Be 1
                $Added[0].Principal | Should -Be 'CORP\GG-Paris-Helpdesk'
                $Added[0].InheritedFrom | Should -Be 'None'
                $Added[0].AppliesTo | Should -Be 'Descendant User objects'

                # Edit: the entry filled in, denied now.
                $Security.Grid.SelectedItems.Clear()
                $Security.Grid.SelectedItems.Add($Added[0])
                $null = Update-OADUCPropertiesSecurityMenu -State $State
                $Security.EditMenuItem.IsVisible | Should -BeTrue
                $Security.RemoveMenuItem.IsVisible | Should -BeTrue
                Invoke-Click $Security.EditMenuItem
                $Edit = $Security.EntryWindow.Tag
                $Edit.Ui.entryPrincipalTextBox.Text | Should -Be 'CORP\GG-Paris-Helpdesk'
                $Edit.Ui.entryKindComboBox.SelectedIndex | Should -Be 3
                $Edit.Ui.entryObjectBox.Text | Should -Be 'Reset Password'
                $Edit.Ui.entryAppliesComboBox.SelectedItem | Should -Be 'Descendant User objects'
                $Edit.Ui.entryTypeComboBox.SelectedIndex = 1
                Invoke-Click $Edit.Ui.entryOkButton
                $Edited = @($Security.Grid.ItemsSource | Where-Object Access -EQ 'Reset Password')
                $Edited.Count | Should -Be 1 -Because 'the entry replaced'
                $Edited[0].Type | Should -Be 'Deny'

                # Remove, once confirmed.
                $Security.Grid.SelectedItems.Clear()
                $Security.Grid.SelectedItems.Add($Edited[0])
                Invoke-Click $Security.RemoveMenuItem
                $Security.ActionWindow.Tag.Ui.actionMessageTextBlock.Text | Should -Be 'Do you want to remove the selected permission(s) from Users?'
                Invoke-Click $Security.ActionWindow.Tag.Ui.actionOkButton
                @($Security.Grid.ItemsSource | Where-Object Access -EQ 'Reset Password').Count | Should -Be 0

                # The general permissions of an account.
                Invoke-Click $Security.AddMenuItem
                $General = $Security.EntryWindow.Tag
                $General.Ui.entryPrincipalTextBox.Text = 'Nobody'
                Invoke-Click $General.Ui.entryOkButton
                $General.Ui.entryErrorTextBlock.Text | Should -Be 'Check at least one permission.'
                $General.Rights['ListChildren'].IsChecked = $true
                $General.Rights['ReadProperty'].IsChecked = $true
                Invoke-Click $General.Ui.entryOkButton
                $General.Ui.entryErrorTextBlock.Text | Should -BeLike "*No object 'Nobody'*"
                $General.Ui.entryPrincipalTextBox.Text = 'NT AUTHORITY\Authenticated Users'
                Invoke-Click $General.Ui.entryOkButton
                @($Security.Grid.ItemsSource | Where-Object { $_.InheritedFrom -eq 'None' }).Access | Should -Be @('List contents, Read all properties')

                # The owner, the inheritance.
                Invoke-Click $Security.OwnerMenuItem
                $Security.ActionWindow.Tag.Ui.actionNameTextBox.Text | Should -Be 'CORP\Domain Admins'
                $Security.ActionWindow.Tag.Ui.actionNameTextBox.Text = 'GG-Paris-Helpdesk'
                Invoke-Click $Security.ActionWindow.Tag.Ui.actionOkButton
                $Security.Owner.Text | Should -Be 'CORP\GG-Paris-Helpdesk'
                Invoke-Click $Security.ConvertMenuItem
                Invoke-Click $Security.ActionWindow.Tag.Ui.actionOkButton
                $Security.Inheritance.Text | Should -Be 'Disabled: only the permissions set on it apply'
                @($Security.Grid.ItemsSource | Where-Object { $_.InheritedFrom -ne 'None' }).Count | Should -Be 0 -Because 'its inherited entries became its own'
                $null = Update-OADUCPropertiesSecurityMenu -State $State
                $Security.EnableMenuItem.IsVisible | Should -BeTrue
                $Security.DisableMenuItem.IsVisible | Should -BeFalse
                Invoke-Click $Security.EnableMenuItem
                Invoke-Click $Security.ActionWindow.Tag.Ui.actionOkButton
                $Security.Inheritance.Text | Should -Be 'The permissions of its container apply to it'
            }
            $Directory.IsReadOnly = $true
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                $Ui.Console.Advanced = $true
                & $Ui.OpenContainer "OU=Lyon,OU=Sites,$Domain"
                Wait-ObjectList $Ui
                & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Users')[0] 'Security'
                $State = @($Ui.Console.PropertyWindows)[-1].Tag
                @($State.Security.Grid.ItemsSource).Count | Should -BeGreaterThan 0 -Because 'a directory read only shows its permissions'
                Update-OADUCPropertiesSecurityMenu -State $State | Should -BeFalse -Because 'and changes nothing'
            }
        }

        It 'Shows the LAPS password of a computer on the LAPS page of its properties when asked for: shown, copied, expired, its history' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer 'OU=Workstations,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'PAR-WS-001')[0]
                & $Ui.UpdateObjectMenu | Should -BeTrue
                $Ui.objectLapsMenuItem.IsVisible | Should -BeTrue
                Invoke-Click $Ui.objectLapsMenuItem
                $Properties = $Ui.Console.PropertyWindows[0]
                $Tabs = Get-OADUCAvaloniaControl $Properties 'propertyTabs'
                $Tabs.SelectedItem.Header | Should -Be 'LAPS' -Because 'opened on its page'
                $State = $Properties.Tag
                $Laps = $State.Laps
                $Laps.Kind.Text | Should -Be 'Windows LAPS'
                $Laps.Password.Text | Should -BeNullOrEmpty -Because 'read when it is asked for, not when the page opens'
                $Laps.Account.Text | Should -BeNullOrEmpty
                $Laps.ExpireButton.IsVisible | Should -BeTrue
                Invoke-Click $Laps.ShowButton
                $Laps.Password.Text | Should -Be 'Tq4#wR8!kM2@vZ6x'
                $Laps.Password.RevealPassword | Should -BeTrue
                $Laps.ShowButton.Content | Should -Be 'Hide password'
                $Laps.Account.Text | Should -Be 'Administrator'
                $Laps.Updated.Text | Should -Be ([datetime]'2026-11-18T07:45:10Z').ToLocalTime().ToString('yyyy-MM-dd HH:mm:ss', [cultureinfo]::InvariantCulture)
                $Laps.HistoryButton.IsVisible | Should -BeFalse -Because 'a clear password of Windows LAPS keeps no history'
                Invoke-Click $Laps.ShowButton
                $Laps.Password.RevealPassword | Should -BeFalse
                $Laps.ShowButton.Content | Should -Be 'Show password'
                Invoke-Click $Laps.CopyButton
                $Laps.Note.Text | Should -Be 'The LAPS password is copied to the clipboard.'
                $Before = [datetime]::UtcNow.AddSeconds(-1)
                Invoke-Click $Laps.ExpireButton
                $Directory.FindObject('PAR-WS-001').LapsExpirationTime | Should -BeGreaterThan $Before
                $Laps.Expiration.Text | Should -Be (Format-OADUCLapsTime $Directory.FindObject('PAR-WS-001').LapsExpirationTime)
                $Laps.Note.Text | Should -Be 'The LAPS password has expired: PAR-WS-001 sets a new one at its next processing cycle.'
                $State.Ui.propertiesErrorTextBlock.IsVisible | Should -BeFalse

                # Legacy LAPS: no account kept.
                & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'PAR-WS-002')[0] 'LAPS'
                $Legacy = @($Ui.Console.PropertyWindows)[-1].Tag.Laps
                Invoke-Click $Legacy.ShowButton
                $Legacy.Password.Text | Should -Be 'Hn7$pB3%cX9&'
                $Legacy.Account.Text | Should -Be 'Not kept by legacy LAPS'
                $Legacy.Kind.Text | Should -Be 'Legacy Microsoft LAPS'

                # Encrypted, with the passwords kept before it.
                $Fs01 = $Directory.FindObject('FS01')
                & $Ui.OpenContainer $Fs01.GetParentDistinguishedName()
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'FS01')[0]
                $null = & $Ui.UpdateObjectMenu
                Invoke-Click $Ui.objectLapsMenuItem
                $Encrypted = @($Ui.Console.PropertyWindows)[-1].Tag.Laps
                Invoke-Click $Encrypted.CopyButton
                $Encrypted.Password.Text | Should -Be 'Wd3@nF7#qL5!xT9$'
                $Encrypted.Password.RevealPassword | Should -BeFalse -Because 'Copy does not show it'
                $Encrypted.Kind.Text | Should -Be 'Windows LAPS (encrypted)'
                $Encrypted.HistoryButton.IsVisible | Should -BeTrue
                Invoke-Click $Encrypted.HistoryButton
                $Encrypted.History.IsVisible | Should -BeTrue
                @($Encrypted.History.ItemsSource.Password) | Should -Be @('Bm6%kR2&vZ8@pQ4#', 'Jy9!cH4$wN1^sE7*') -Because 'newest first'
                @($Encrypted.History.Columns.Header) | Should -Be @('Updated', 'Account', 'Password')

                # A computer without LAPS, a user: no LAPS.
                & $Ui.OpenContainer 'OU=Staging,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'NEW-WS-1234')[0]
                $null = & $Ui.UpdateObjectMenu
                $Ui.objectLapsMenuItem.IsVisible | Should -BeFalse
                & $Ui.ShowProperties $Ui.objectGrid.SelectedItem
                @((Get-OADUCAvaloniaControl @($Ui.Console.PropertyWindows)[-1] 'propertyTabs').Items.Header) | Should -Not -Contain 'LAPS'
                & $Ui.OpenContainer $Paris
                Wait-ObjectList $Ui
                $Ui.objectGrid.SelectedItem = @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Bob Durand')[0]
                $null = & $Ui.UpdateObjectMenu
                $Ui.objectLapsMenuItem.IsVisible | Should -BeFalse
            }
            $Directory.IsReadOnly = $true
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer 'OU=Workstations,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'PAR-WS-001')[0] 'LAPS'
                $Laps = $Ui.Console.PropertyWindows[0].Tag.Laps
                $Laps.ExpireButton.IsVisible | Should -BeFalse -Because 'nothing is changed in a directory read only'
                Invoke-Click $Laps.ShowButton
                $Laps.Password.Text | Should -Be 'Tq4#wR8!kM2@vZ6x' -Because 'a read'
            }
        }

        It 'Says on the LAPS page why the password is not read' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Directory.FindObject('PAR-WS-001').LapsData.Password = ''
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.OpenContainer 'OU=Workstations,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
                Wait-ObjectList $Ui
                & $Ui.ShowProperties @($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'PAR-WS-001')[0] 'LAPS'
                $State = $Ui.Console.PropertyWindows[0].Tag
                Invoke-Click $State.Laps.ShowButton
                $State.Ui.propertiesErrorTextBlock.Text | Should -Be 'The LAPS password of PAR-WS-001 is encrypted and is not decrypted: The description of the domain gives no password for it.'
                $State.Laps.Password.RevealPassword | Should -BeFalse
                $State.Laps.Read | Should -BeNullOrEmpty
            }
        }

        It 'Says why a search cannot be made' {
            $Directory = [OADUCLdapDirectory]::new('corp.contoso.com', 'DC=corp,DC=contoso,DC=com', 'dc1.corp.contoso.com', 'Samba AD')
            Mock Read-OADUCContainerObject { }
            Mock Find-OADUCLdapObject { throw 'Size limit exceeded' }
            Mock Write-OADUCLogEntry { }
            Start-OADUCUsersWindow -Directory $Directory -OnShown {
                param($Ui)
                Wait-ObjectList $Ui
                $Ui.searchTextBox.Text = 'a'
                & $Ui.Search
                Invoke-UiLoop -Until { $Ui.Console.Search -and $Ui.Console.Search.Done }
                $Ui.objectStatusTextBlock.Text | Should -Be 'The search cannot be made: Size limit exceeded'
            }
            Should -Invoke Write-OADUCLogEntry -ParameterFilter { $Level -eq 'Error' -and $Source -eq 'Users and Computers' }
        }

        It 'Shows the sample as a demonstration, and speaks French' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Directory.IsDemonstration = $true
            try {
                Start-OADUCUsersWindow -Directory $Directory -Language 'fr-FR' -OnShown {
                    param($Ui)
                    $Ui.Window.Title | Should -Be 'Utilisateurs et ordinateurs'
                    $Ui.demoBanner.IsVisible | Should -BeTrue
                    $Ui.subtitleTextBlock.Text | Should -Be ("D$([char]0xE9)monstration : le domaine d'exemple corp.contoso.com")
                    @($Ui.objectGrid.Columns | ForEach-Object Header) | Should -Be @('Nom', 'Type', 'Description', 'Dossier')
                    @($Ui.searchTypeComboBox.Items | ForEach-Object Content) | Should -Be @('Tous les types', 'Utilisateurs', 'Groupes', 'Ordinateurs', 'Contacts')
                    & $Ui.OpenContainer 'CN=Users,DC=corp,DC=contoso,DC=com'
                    Wait-ObjectList $Ui
                    ($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Domain Admins').Type | Should -Be ("Groupe de s$([char]0xE9)curit$([char]0xE9) - Global")
                    ($Ui.objectGrid.ItemsSource | Where-Object Name -EQ 'Administrator').Type | Should -Be 'Utilisateur'
                    $Ui.objectCountTextBlock.Text | Should -Be '7 objet(s)'
                    @($Ui.statusBarList.ItemsSource).Text | Should -Contain ("Aucun contr$([char]0xF4)leur de domaine : annuaire de d$([char]0xE9)monstration")
                }
            } finally { $null = Set-OADUCLanguage -Language 'en-US' }
        }

        It 'Opens from Show-OADUCUsersAndComputers: the domain read, else the sample when the computer is in no domain' {
            Mock Start-OADUCUsersWindow { $script:Opened = @{ Directory = $Directory; DirectoryError = $DirectoryError; DomainParameters = $DomainParameters; Language = $Language } }
            Mock Get-OADUCPlatform { [OADUCPlatform]@{ ComputerName = 'pc'; OperatingSystem = 'Windows' } }
            try {
                Show-OADUCUsersAndComputers -Language 'fr-FR'
                $script:Opened.Directory.IsDemonstration | Should -BeTrue
                $script:Opened.Directory.DomainName | Should -Be 'corp.contoso.com'
                $script:Opened.Language | Should -Be 'fr-FR'
                Mock Get-OADUCDirectory { throw 'LDAP connection failed' }
                Show-OADUCUsersAndComputers -Server 'dc1.corp.contoso.com' -Language 'en-US'
                $script:Opened.Directory | Should -BeNullOrEmpty
                $script:Opened.DirectoryError | Should -Be 'LDAP connection failed'
                $script:Opened.DomainParameters.Server | Should -Be 'dc1.corp.contoso.com'
            } finally { $null = Set-OADUCLanguage -Language 'en-US' }
        }
    }

    Describe 'Password Settings window' -Skip:$AvaloniaMissing {
        BeforeAll {
            # The accounts and the PSOs of the tests of HGPM.
            $PolicySample = Join-Path $PSScriptRoot 'OADUC.PasswordPolicy.sample.json'
            function Get-PolicyRow {
                param($Ui, [string]$Name)
                @($Ui.policiesList.ItemsSource | Where-Object Name -EQ $Name)[0]
            }
        }

        It 'Lists the PSOs by order of priority, the details of the one selected, the policy of the domain, and its menu' {
            $Directory = Import-OADUCDirectory -Path $PolicySample
            Start-OADUCPasswordPolicyWindow -Directory $Directory -OnShown {
                param($Ui)
                $Ui.Window.Title | Should -Be 'Password Settings'
                $Ui.policiesView.IsVisible | Should -BeTrue
                $Ui.resultantView.IsVisible | Should -BeFalse
                @($Ui.policiesList.ItemsSource).Count | Should -Be 7
                @($Ui.policiesList.ItemsSource)[0].Name | Should -Be 'PSO - VPN Users'
                $Ui.policiesHeaderTextBlock.Text | Should -Be '7 password settings objects, by order of priority (the lowest precedence first)'
                $Ui.domainPolicyTextBlock.Text | Should -Be '7 characters, history 24, expires after 42 days, no lockout'
                (Get-PolicyRow $Ui 'PSO - Tier 0 Admins').IsProtected | Should -BeTrue
                $Ui.policyEmptyTextBlock.IsVisible | Should -BeTrue
                $Ui.policiesList.SelectedItem = Get-PolicyRow $Ui 'PSO - Tier 0 Admins'
                $Ui.policyTitleTextBlock.Text | Should -Be 'PSO - Tier 0 Admins'
                @($Ui.policySettingsList.ItemsSource | Where-Object Key -EQ 'Minimum password length')[0].Value | Should -Be '20 characters'
                @($Ui.policySettingsList.ItemsSource | Where-Object Key -EQ 'Account will be locked out')[0].Value | Should -Be 'Until an administrator manually unlocks the account'
                $Ui.appliesToHeaderTextBlock.Text | Should -Be 'Directly Applies To (1)'
                @($Ui.appliesToList.ItemsSource.Name) | Should -Be @('Tier 0 Admins')
                @($Ui.appliesToList.ItemsSource.Kind) | Should -Be @('Global security group')
                & $Ui.UpdateMenu | Should -BeTrue
                $Ui.policyNewMenuItem.IsVisible | Should -BeTrue
                $Ui.policyPropertiesMenuItem.IsVisible | Should -BeTrue
                $Ui.policyDeleteMenuItem.IsVisible | Should -BeTrue
                $Ui.policiesList.SelectedItem = $null
                & $Ui.UpdateMenu | Should -BeTrue -Because 'New, anywhere in the list'
                $Ui.policyPropertiesMenuItem.IsVisible | Should -BeFalse
                $Ui.policyNewSeparator.IsVisible | Should -BeFalse
                $Ui.demoBanner.IsVisible | Should -BeFalse
                $Ui.errorBanner.IsVisible | Should -BeFalse
            }
        }

        It 'Creates a PSO in its window once its settings are right, then changes it' {
            $Directory = Import-OADUCDirectory -Path $PolicySample
            Start-OADUCPasswordPolicyWindow -Directory $Directory -OnShown {
                param($Ui)
                Invoke-Click $Ui.policyNewMenuItem
                $Editor = $Ui.Pso.EditorWindow
                $Editor.Title | Should -Be 'Create Password Settings'
                $Editor.Owner | Should -Be $Ui.Window
                $State = $Editor.Tag
                $State.Ui.editorProtectCheckBox.IsChecked | Should -BeTrue -Because 'as the Administrative Center'
                $State.Ui.editorEnforceLockoutCheckBox.IsChecked | Should -BeFalse
                $State.Ui.editorLockoutPanel.IsEnabled | Should -BeFalse
                $State.Ui.editorNameTextBox.Text = 'PSO - Helpdesk'
                Invoke-Click $State.Ui.editorOkButton
                $State.Ui.editorErrorTextBlock.Text | Should -Be 'The precedence is a number of 1 or more.'
                $State.Ui.editorPrecedenceUpDown.Value = 3
                $State.Ui.editorEnforceMinAgeCheckBox.IsChecked = $true
                $State.Ui.editorMinAgeUpDown.Value = 50
                Invoke-Click $State.Ui.editorOkButton
                $State.Ui.editorErrorTextBlock.Text | Should -Be 'The minimum password age is shorter than the maximum password age.'
                $State.Ui.editorMinAgeUpDown.Value = 2
                $State.Ui.editorEnforceLockoutCheckBox.IsChecked = $true
                $State.Ui.editorLockoutPanel.IsEnabled | Should -BeTrue
                $State.Ui.editorSubjectSearchTextBox.Text = 'jdup'
                Invoke-Click $State.Ui.editorSubjectSearchButton
                @($State.Ui.editorSubjectResultsList.ItemsSource.Name) | Should -Be @('Jean Dupont')
                $State.Ui.editorSubjectResultsList.SelectedItems.Add(@($State.Ui.editorSubjectResultsList.ItemsSource)[0])
                Invoke-Click $State.Ui.editorSubjectAddButton
                Invoke-Click $State.Ui.editorSubjectAddButton
                @($State.Ui.editorSubjectsList.ItemsSource.Name) | Should -Be @('Jean Dupont') -Because 'once'
                Invoke-Click $State.Ui.editorOkButton
                $Editor.IsVisible | Should -BeFalse
                $Ui.Pso.EditorWindow | Should -BeNullOrEmpty
                $Ui.policiesList.SelectedItem.Name | Should -Be 'PSO - Helpdesk'
                @($Ui.policiesList.ItemsSource)[0].Name | Should -Be 'PSO - Helpdesk' -Because 'by order of priority'
                $Ui.policyStatusTextBlock.Text | Should -Be 'Saved: PSO - Helpdesk.'
                $New = $Ui.Pso.Store.FindPolicy('PSO - Helpdesk')
                $New.MinPasswordAge | Should -Be ([TimeSpan]::FromDays(2))
                $New.LockoutThreshold | Should -Be 5
                $New.ProtectedFromAccidentalDeletion | Should -BeTrue
                (Resolve-OADUCPasswordPolicy -Store $Ui.Pso.Store -Account $Ui.Pso.Store.ResolveAccount('jdupont')).AppliedPolicy | Should -Be 'PSO - Helpdesk'

                & $Ui.OpenEditor -Policy $New
                $State = $Ui.Pso.EditorWindow.Tag
                $Ui.Pso.EditorWindow.Title | Should -Be 'Password Settings: PSO - Helpdesk'
                $State.Ui.editorMinLengthUpDown.Value = 18
                $State.Ui.editorSubjectsList.SelectedItems.Add(@($State.Ui.editorSubjectsList.ItemsSource)[0])
                Invoke-Click $State.Ui.editorSubjectRemoveButton
                Invoke-Click $State.Ui.editorOkButton
                $New.MinPasswordLength | Should -Be 18
                $New.AppliesTo.Count | Should -Be 0
                $New.MinPasswordAge | Should -Be ([TimeSpan]::FromDays(2)) -Because 'what is not changed stays'
            }
        }

        It 'Deletes a PSO once confirmed, and keeps one protected from accidental deletion' {
            $Directory = Import-OADUCDirectory -Path $PolicySample
            Start-OADUCPasswordPolicyWindow -Directory $Directory -OnShown {
                param($Ui)
                $Ui.policiesList.SelectedItem = Get-PolicyRow $Ui 'PSO - Tier 0 Admins'
                Invoke-Click $Ui.policyDeleteMenuItem
                $Ui.policyStatusTextBlock.Text | Should -Be 'PSO - Tier 0 Admins is protected from accidental deletion: clear the protection in its properties first.'
                $Ui.Pso.ActionWindow | Should -BeNullOrEmpty
                $Ui.policiesList.SelectedItem = Get-PolicyRow $Ui 'PSO - IT Staff'
                Invoke-Click $Ui.policyDeleteMenuItem
                $Confirm = $Ui.Pso.ActionWindow
                $Confirm.Tag.Ui.actionMessageTextBlock.Text | Should -BeLike 'Delete the password settings object PSO - IT Staff?*'
                Invoke-Click $Confirm.Tag.Ui.actionOkButton
                @($Ui.policiesList.ItemsSource).Count | Should -Be 6
                Get-PolicyRow $Ui 'PSO - IT Staff' | Should -BeNullOrEmpty
                $Ui.policyStatusTextBlock.Text | Should -Be 'PSO - IT Staff deleted.'
            }
        }

        It 'Shows what applies to a user and why, a search of the users and groups' {
            $Directory = Import-OADUCDirectory -Path $PolicySample
            Start-OADUCPasswordPolicyWindow -Directory $Directory -Identity bdurand -OnShown {
                param($Ui)
                $Ui.resultantView.IsVisible | Should -BeTrue -Because '-Identity opens the Resultant Password Settings view'
                $Ui.resultTitleTextBlock.Text | Should -Be 'Bob Durand (User)'
                $Ui.appliedNameTextBlock.Text | Should -Be 'PSO - Tier 1 Admins'
                $Ui.appliedSourceTextBlock.Text | Should -Be 'Computed from the password settings objects and the groups of the account.'
                @($Ui.candidatesList.ItemsSource.Status) | Should -Be @('Ignored', 'Applies', 'Not applied', 'Not applied')
                @($Ui.candidatesList.ItemsSource)[3].Name | Should -Be 'Default domain password policy'
                @($Ui.resultSettingsList.ItemsSource | Where-Object Key -EQ 'Minimum password length')[0].Value | Should -Be '16 characters'
                $Ui.groupRuleTextBlock.Text | Should -BeLike 'A password settings object applied to a group reaches its members through global security groups only.*'
                $Ui.identitySearchTextBox.Text = 'Tier'
                & $Ui.Search
                $Ui.identityStatusTextBlock.Text | Should -Be '3 users and groups found.'
                $Ui.identitiesList.SelectedItem = @($Ui.identitiesList.ItemsSource | Where-Object Name -EQ 'Tier 2 Admins')[0]
                $Ui.appliedCaptionTextBlock.Text | Should -Be 'Password settings its members get through this group'
                $Ui.appliedNameTextBlock.Text | Should -Be 'PSO - Tier 2 Admins'
                Invoke-Click $Ui.policiesButton
                $Ui.policiesView.IsVisible | Should -BeTrue
                $Ui.policiesButton.Classes.Contains('active') | Should -BeTrue
            }
        }

        It 'Changes nothing in a directory read only, shows the sample as a demonstration, says why a domain is not read' {
            $Directory = Import-OADUCDirectory -Path $PolicySample
            $Directory.IsReadOnly = $true
            $Directory.IsDemonstration = $true
            Start-OADUCPasswordPolicyWindow -Directory $Directory -OnShown {
                param($Ui)
                $Ui.demoBanner.IsVisible | Should -BeTrue
                $Ui.subtitleTextBlock.Text | Should -Be 'Demonstration: the sample domain corp.contoso.com'
                $Ui.policiesList.SelectedItem = Get-PolicyRow $Ui 'PSO - IT Staff'
                & $Ui.UpdateMenu | Should -BeTrue
                $Ui.policyNewMenuItem.IsVisible | Should -BeFalse
                $Ui.policyDeleteMenuItem.IsVisible | Should -BeFalse
                $Ui.policyPropertiesMenuItem.IsVisible | Should -BeTrue -Because 'its settings can be read'
                Invoke-Click $Ui.policyPropertiesMenuItem
                $State = $Ui.Pso.EditorWindow.Tag
                $State.Ui.editorOkButton.IsEnabled | Should -BeFalse
                $State.Ui.editorErrorTextBlock.Text | Should -Be 'The directory is read only: nothing is changed.'
            }
            Start-OADUCPasswordPolicyWindow -Directory $null -DirectoryError 'The server is not operational.' -OnShown {
                param($Ui)
                $Ui.errorBanner.IsVisible | Should -BeTrue
                $Ui.errorBannerTextBlock.Text | Should -Be 'The domain could not be read: The server is not operational.'
                @($Ui.policiesList.ItemsSource).Count | Should -Be 0
                & $Ui.UpdateMenu | Should -BeFalse -Because 'nothing to show without the domain'
                $Ui.identitySearchButton.IsEnabled | Should -BeFalse
            }
        }

        It 'Speaks French' {
            try {
                $null = Set-OADUCLanguage -Language 'fr-FR'
                Start-OADUCPasswordPolicyWindow -Directory (Import-OADUCDirectory -Path $PolicySample) -Language 'fr-FR' -OnShown {
                    param($Ui)
                    $Ui.Window.Title | Should -Be "Param`u{E8}tres de mot de passe"
                    $Ui.policyNewMenuItem.Header | Should -Be "Nouveaux param`u{E8}tres de mot de passe..."
                    $Ui.policiesList.SelectedItem = Get-PolicyRow $Ui 'PSO - Tier 0 Admins'
                    @($Ui.policySettingsList.ItemsSource | Where-Object Key -EQ 'Longueur minimale du mot de passe')[0].Value | Should -Be "20 caract`u{E8}res"
                }
            } finally { $null = Set-OADUCLanguage -Language 'en-US' }
        }
    }

    Describe 'Delegation and Roles window' -Skip:$AvaloniaMissing {
        BeforeAll {
            $Domain = 'DC=corp,DC=contoso,DC=com'
            $LyonUsers = "OU=Users,OU=Lyon,OU=Sites,$Domain"
        }

        It 'Lists the roles of the domain, the details of the one selected and who holds it, and its menu' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            New-OADUCDelegationRole -Directory $Directory -Name 'Helpdesk' -Description 'Passwords and unlocking' -Task ResetUserPasswords, UnlockUsers `
                -Permission @{ rights = 'ReadProperty', 'WriteProperty'; objectType = 'mail'; appliesTo = 'Descendants'; inheritedObjectType = 'user' }
            New-OADUCDelegationRole -Directory $Directory -Name 'Readers' -Task ReadUsers
            Grant-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -Role 'Helpdesk'
            Start-OADUCDelegationConsole -Directory $Directory -OnShown {
                param($Ui)
                $Ui.Window.Title | Should -Be 'Delegation and Roles'
                $Ui.rolesView.IsVisible | Should -BeTrue
                $Ui.assignmentsView.IsVisible | Should -BeFalse
                $Ui.rolesHeaderTextBlock.Text | Should -Be '2 roles, in the configuration of the domain: the same for every console'
                $Rows = @($Ui.rolesList.ItemsSource)
                @($Rows.Name) | Should -Be @('Helpdesk', 'Readers')
                $Rows[0].Summary | Should -Be '2 tasks, 1 permission of its own - granted 2 times, 1 partial' -Because 'the users of Paris have its tasks, not its permission'
                $Rows[1].Summary | Should -Be '1 task - not granted'
                $Ui.roleEmptyTextBlock.IsVisible | Should -BeTrue
                $Ui.rolesList.SelectedItem = $Rows[0]
                $Ui.roleTitleTextBlock.Text | Should -Be 'Helpdesk'
                $Ui.roleDescriptionTextBlock.Text | Should -Be 'Passwords and unlocking'
                @($Ui.roleTasksList.ItemsSource) | Should -Be @('Reset user passwords and force password change at next logon', 'Unlock user accounts')
                @($Ui.rolePermissionsList.ItemsSource).Access | Should -Be 'Read and write mail'
                @($Ui.rolePermissionsList.ItemsSource).AppliesTo | Should -Be 'Descendant User objects'
                $Ui.roleHoldersHeaderTextBlock.Text | Should -Be 'Held by (2)'
                @($Ui.roleHoldersList.ItemsSource.Account | Select-Object -Unique) | Should -Be @('CORP\GG-Paris-Helpdesk')
                @($Ui.roleHoldersList.ItemsSource.Container) | Should -Be @('corp.contoso.com/Sites/Lyon/Users', 'corp.contoso.com/Sites/Paris/Users')
                @($Ui.roleHoldersList.ItemsSource.State) | Should -Be @('Granted', 'Partial: 1 entry missing')
                @($Ui.roleHoldersList.ItemsSource.Opacity) | Should -Be @(1, 1)
                & $Ui.UpdateRoleMenu | Should -BeTrue
                $Ui.roleNewMenuItem.IsVisible | Should -BeTrue
                $Ui.roleEditMenuItem.IsVisible | Should -BeTrue
                $Ui.roleDeleteMenuItem.IsVisible | Should -BeTrue
                $Ui.roleDelegateMenuItem.IsVisible | Should -BeTrue
                $Ui.rolesList.SelectedItem = $null
                & $Ui.UpdateRoleMenu | Should -BeTrue -Because 'New role, anywhere in the list'
                $Ui.roleEditMenuItem.IsVisible | Should -BeFalse
                $Ui.roleNewSeparator.IsVisible | Should -BeFalse
                $Ui.demoBanner.IsVisible | Should -BeFalse
                $Ui.errorBanner.IsVisible | Should -BeFalse

                # New role: in the window of a role owned by the console; listed once saved.
                Invoke-Click $Ui.roleNewMenuItem
                $Editor = $Ui.Rbac.RoleWindow
                $Editor.Owner | Should -Be $Ui.Window
                $Editor.Tag.Ui.roleNameTextBox.Text = 'Group managers'
                $Editor.Tag.Tasks['ModifyGroupMembership'].IsChecked = $true
                Invoke-Click $Editor.Tag.Ui.roleOkButton
                @($Ui.rolesList.ItemsSource.Name) | Should -Be @('Helpdesk', 'Readers', 'Group managers')
                $Ui.statusTextBlock.Text | Should -Be 'The roles of the domain are saved.'

                # Delegate this role: the container chosen, then the window Delegation of Control, the role checked.
                $Ui.rolesList.SelectedItem = @($Ui.rolesList.ItemsSource | Where-Object Name -EQ 'Readers')[0]
                Invoke-Click $Ui.roleDelegateMenuItem
                $Choose = $Ui.Rbac.ActionWindow.Tag
                $Choose.Ui.actionMessageTextBlock.Text | Should -Be 'The organizational unit or the container to delegate the control of:'
                $Choose.Ui.actionTreeView.SelectedItem = @(@(@($Choose.Ui.actionTreeView.ItemsSource)[0].Children | Where-Object Header -EQ 'Sites')[0].Children | Where-Object Header -EQ 'Lyon')[0]
                Invoke-Click $Choose.Ui.actionOkButton
                $Delegation = $Ui.Rbac.DelegationWindow.Tag
                $Delegation.Container.Name | Should -Be 'Lyon'
                $Delegation.Roles['Readers'].IsChecked | Should -BeTrue
                $Delegation.Roles['Helpdesk'].IsChecked | Should -BeFalse
                $Delegation.Principals.Add(@{ Name = 'CORP\GG-Paris-Helpdesk'; Sid = (Resolve-OADUCPrincipalSid -Directory $Directory -Principal 'GG-Paris-Helpdesk') })
                Invoke-Click $Delegation.Ui.delegationOkButton
                $Delegation.Done | Should -BeTrue
                $Ui.statusTextBlock.Text | Should -Be 'The control of Lyon is delegated.'
                @($Ui.rolesList.ItemsSource | Where-Object Name -EQ 'Readers')[0].Summary | Should -Be '1 task - granted once'
            }
        }

        It 'Adds the predefined roles the domain has not yet, from the menu of the list of the roles' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCDelegationConsole -Directory $Directory -OnShown {
                param($Ui)
                $Ui.rolesEmptyTextBlock.IsVisible | Should -BeTrue
                $Ui.rolesEmptyTextBlock.Text | Should -BeLike '*Right-click here to add the predefined roles, or to create one*'
                & $Ui.UpdateRoleMenu | Should -BeTrue
                $Ui.rolePredefinedMenuItem.IsVisible | Should -BeTrue
                Invoke-Click $Ui.rolePredefinedMenuItem
                @($Ui.rolesList.ItemsSource.Name) | Should -Be @('Helpdesk', 'Account managers', 'Group managers', 'Group members', 'Workstation technicians', 'LAPS readers', 'Readers', 'Group Policy links', 'Phone book')
                $Ui.statusTextBlock.Text | Should -BeLike '9 predefined roles added: Helpdesk, Account managers, *, Phone book.'
                $Ui.rolesEmptyTextBlock.IsVisible | Should -BeFalse
                # The sample delegates two tasks of the helpdesk on the users of Paris: the helpdesk, partial.
                @($Ui.rolesList.ItemsSource)[0].Summary | Should -Be '3 tasks - granted once, 1 partial'
                @($Ui.rolesList.ItemsSource)[1].Summary | Should -Be '3 tasks - not granted'
                & $Ui.UpdateRoleMenu | Should -BeTrue
                $Ui.rolePredefinedMenuItem.IsVisible | Should -BeFalse -Because 'the domain has them all'
            }
            @(Get-OADUCDelegationRole -Directory $Directory).Count | Should -Be 9
        }

        It 'Says who holds what, the drift of a role, and grants its missing entries again or takes it back' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            New-OADUCDelegationRole -Directory $Directory -Name 'Helpdesk' -Task ResetUserPasswords, UnlockUsers
            Grant-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -Role 'Helpdesk'
            Grant-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -Task ModifyGroupMembership
            Set-OADUCDelegationRole -Directory $Directory -Name 'Helpdesk' -Task ResetUserPasswords, UnlockUsers, ReadUsers
            Start-OADUCDelegationConsole -Directory $Directory -StartView Assignments -OnShown {
                param($Ui)
                $Ui.assignmentsView.IsVisible | Should -BeTrue
                $Rows = @($Ui.assignmentGrid.ItemsSource)
                @($Rows | ForEach-Object { "$($_.Container) | $($_.Granted) | $($_.Kind) | $($_.State)" }) | Should -Be @(
                    'corp.contoso.com/Sites/Lyon/Users | Helpdesk | Role | Partial: 1 entry missing'
                    'corp.contoso.com/Sites/Lyon/Users | Reset user passwords and force password change at next logon | Task | Granted'
                    'corp.contoso.com/Sites/Lyon/Users | Unlock user accounts | Task | Granted'
                    'corp.contoso.com/Sites/Lyon/Users | Modify the membership of a group | Task | Granted'
                    'corp.contoso.com/Sites/Paris/Users | Helpdesk | Role | Partial: 1 entry missing'
                    'corp.contoso.com/Sites/Paris/Users | Reset user passwords and force password change at next logon | Task | Granted'
                    'corp.contoso.com/Sites/Paris/Users | Unlock user accounts | Task | Granted'
                    'corp.contoso.com/Sites/Paris/Workstations | Create, delete, and manage computer accounts | Task | Partial: 1 entry missing'
                ) -Because 'the containers in the order of the tree, the roles of each one first, then its tasks; a task of a role partial is said too'
                $Ui.assignmentsHeaderTextBlock.Text | Should -Be '8 roles and tasks given on 3 containers - 3 partial: entries are missing'
                $Ui.assignmentFilterTextBox.Text = 'Workstations'
                @($Ui.assignmentGrid.ItemsSource).Count | Should -Be 1
                $Ui.assignmentFilterTextBox.Text = 'nothing like it'
                $Ui.assignmentsEmptyTextBlock.Text | Should -Be 'Nothing matches the filter.'
                $Ui.assignmentFilterTextBox.Text = ''

                # Grant the missing entries again: the role granted, its tasks said by it.
                $Ui.assignmentGrid.SelectedItem = @($Ui.assignmentGrid.ItemsSource)[0]
                & $Ui.UpdateAssignmentMenu | Should -BeTrue
                $Ui.assignmentRepairMenuItem.IsVisible | Should -BeTrue
                $Ui.assignmentRevokeMenuItem.IsVisible | Should -BeTrue
                Invoke-Click $Ui.assignmentRepairMenuItem
                $Ui.statusTextBlock.Text | Should -Be 'Helpdesk is granted again to CORP\GG-Paris-Helpdesk on Users.'
                @(@($Ui.assignmentGrid.ItemsSource) | Where-Object Container -EQ 'corp.contoso.com/Sites/Lyon/Users' | ForEach-Object { "$($_.Granted) $($_.State)" }) | Should -Be @(
                    'Helpdesk Granted', 'Modify the membership of a group Granted')

                # Take back, once confirmed.
                $Ui.assignmentGrid.SelectedItem = @($Ui.assignmentGrid.ItemsSource | Where-Object Granted -EQ 'Modify the membership of a group')[0]
                $null = & $Ui.UpdateAssignmentMenu
                $Ui.assignmentRepairMenuItem.IsVisible | Should -BeFalse -Because 'all its entries are there'
                Invoke-Click $Ui.assignmentRevokeMenuItem
                $Ui.Rbac.ActionWindow.Tag.Ui.actionMessageTextBlock.Text | Should -Be 'Take back Modify the membership of a group from CORP\GG-Paris-Helpdesk on corp.contoso.com/Sites/Lyon/Users? Its entries are removed from the container.'
                Invoke-Click $Ui.Rbac.ActionWindow.Tag.Ui.actionOkButton
                @($Ui.assignmentGrid.ItemsSource | Where-Object Granted -EQ 'Modify the membership of a group').Count | Should -Be 0
                @(Get-OADUCDelegation -Directory $Directory -Identity $LyonUsers).Task | Should -Not -Contain 'ModifyGroupMembership'

                # Delegate Control on the container of the row.
                $Ui.assignmentGrid.SelectedItem = @($Ui.assignmentGrid.ItemsSource)[0]
                Invoke-Click $Ui.assignmentDelegateMenuItem
                $Ui.Rbac.DelegationWindow.Tag.Container.DistinguishedName | Should -Be $LyonUsers
            }

            # Nothing changed in a directory read only, and an account greys what it does not manage.
            $Directory.IsReadOnly = $true
            Start-OADUCDelegationConsole -Directory $Directory -StartView Assignments -OnShown {
                param($Ui)
                $Ui.assignmentGrid.SelectedItem = @($Ui.assignmentGrid.ItemsSource)[0]
                & $Ui.UpdateAssignmentMenu | Should -BeFalse
                & $Ui.ShowView 'Roles'
                $Ui.rolesList.SelectedItem = @($Ui.rolesList.ItemsSource)[0]
                $null = & $Ui.UpdateRoleMenu
                $Ui.roleNewMenuItem.IsVisible | Should -BeFalse
                $Ui.roleDelegateMenuItem.IsVisible | Should -BeFalse
            }
        }

        It 'Opens on the sample as a demonstration, and speaks French' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Directory.IsDemonstration = $true
            try {
                Start-OADUCDelegationConsole -Directory $Directory -Language 'fr-FR' -OnShown {
                    param($Ui)
                    $Ui.demoBanner.IsVisible | Should -BeTrue
                    $Ui.Window.Title | Should -Be "D`u{E9}l`u{E9}gation et r`u{F4}les"
                    $Ui.rolesEmptyTextBlock.IsVisible | Should -BeTrue
                    $Ui.roleNewMenuItem.Header | Should -Be "Nouveau r`u{F4}le..."
                    $Ui.rolePredefinedMenuItem.Header | Should -Be "Ajouter les r`u{F4}les pr`u{E9}d`u{E9}finis"
                    $Ui.rolesEmptyTextBlock.Text | Should -BeLike "*ajouter les r`u{F4}les pr`u{E9}d`u{E9}finis*"
                    @($Ui.assignmentGrid.Columns.Header) | Should -Be @('Conteneur', 'Compte', "R`u{F4}le ou t`u{E2}che", 'Type', "`u{C9}tat")
                }
            } finally { $null = Set-OADUCLanguage -Language 'en-US' }
        }
    }

    Describe 'DNS Manager window' -Skip:$AvaloniaMissing {
        It 'Shows the zones of the domain, the folders and records of a zone as the DNS Manager does' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCDnsManagerWindow -Directory $Directory -OnShown {
                param($Ui)
                $Ui.Window.Title | Should -Be 'DNS Manager'
                $Root = @($Ui.dnsTreeView.ItemsSource)[0]
                $Root.Header | Should -Be 'corp.contoso.com'
                @($Root.Children.Header) | Should -Be @('Forward Lookup Zones', 'Reverse Lookup Zones')
                @($Root.Children[0].Children.Header) | Should -Be @('_msdcs.corp.contoso.com', 'corp.contoso.com')
                @($Ui.recordGrid.ItemsSource.Name) | Should -Be @('_msdcs.corp.contoso.com', 'corp.contoso.com', '0.10.in-addr.arpa') -Because 'the domain lists its zones'
                @($Ui.recordGrid.ItemsSource.Type | Select-Object -Unique) | Should -Be @('Active Directory-Integrated Primary')

                # A zone: its folders, then its records; the line of the zone.
                $Zone = & $Ui.SelectZone -Name 'corp.contoso.com'
                $Ui.nodeTitleTextBlock.Text | Should -Be 'corp.contoso.com'
                $Ui.nodePathTextBlock.Text | Should -Be 'Active Directory-Integrated Primary - All DNS servers in this domain - Dynamic updates: Secure only - Aging: no-refresh 168 h, refresh 168 h'
                @($Zone.Children.Header) | Should -Be @('_sites', '_tcp', '_udp')
                $Rows = @($Ui.recordGrid.ItemsSource)
                @($Rows | Where-Object Kind -EQ 'Folder' | ForEach-Object Name) | Should -Be @('_sites', '_tcp', '_udp')
                $Soa = @($Rows | Where-Object Kind -EQ 'Record')[0]
                "$($Soa.Name) | $($Soa.Type) | $($Soa.Data) | $($Soa.TimeStamp)" | Should -Be '(same as parent folder) | Start of Authority (SOA) | [214], dc01.corp.contoso.com., hostmaster.corp.contoso.com. | static'
                @($Rows | Where-Object Name -EQ 'fs01').TimeStamp | Should -Be 'static'
                @($Rows | Where-Object Name -EQ 'par-ws-001').TimeStamp | Should -Not -Be 'static' -Because 'a record its computer refreshes'
                @($Rows | Where-Object Name -EQ 'dc01' | ForEach-Object Type) | Should -Be @('Host (A)', 'IPv6 Host (AAAA)')
                @($Rows | Where-Object Name -EQ 'intranet').Data | Should -Be 'fs01.corp.contoso.com.'

                # A folder opened from the list: its records by their first label.
                & $Ui.OpenRow @($Rows | Where-Object Name -EQ '_tcp')[0]
                $Ui.nodeTitleTextBlock.Text | Should -Be '_tcp'
                $Ui.nodePathTextBlock.Text | Should -Be '_tcp.corp.contoso.com'
                @($Ui.recordGrid.ItemsSource | ForEach-Object { "$($_.Name) $($_.Data)" }) | Should -Be @(
                    '_gc [0][100][3268] dc01.corp.contoso.com.', '_kerberos [0][100][88] dc01.corp.contoso.com.', '_kerberos [0][100][88] dc02.corp.contoso.com.'
                    '_kpasswd [0][100][464] dc01.corp.contoso.com.', '_ldap [0][100][389] dc01.corp.contoso.com.', '_ldap [0][100][389] dc02.corp.contoso.com.')

                # The zone of the forest, a folder below a folder; the reverse zone and its folders.
                $null = & $Ui.SelectZone -Name '_msdcs.corp.contoso.com' -Folder '_tcp.dc'
                $Ui.nodePathTextBlock.Text | Should -Be '_tcp.dc._msdcs.corp.contoso.com'
                @($Ui.recordGrid.ItemsSource.Name) | Should -Be @('_kerberos', '_ldap', '_ldap')
                $Reverse = & $Ui.SelectZone -Name '0.10.in-addr.arpa'
                @($Reverse.Children.Header) | Should -Be @('0', '1')
                $null = & $Ui.SelectZone -Name '0.10.in-addr.arpa' -Folder '1'
                @($Ui.recordGrid.ItemsSource | ForEach-Object { "$($_.Name) $($_.Type) $($_.Data)" }) | Should -Be @('101 Pointer (PTR) par-ws-001.corp.contoso.com.', '102 Pointer (PTR) par-ws-002.corp.contoso.com.')

                # Refresh: the folder shown stays.
                & $Ui.Refresh
                $Ui.nodePathTextBlock.Text | Should -Be '1.0.10.in-addr.arpa'
                $Ui.demoBanner.IsVisible | Should -BeFalse
            }
        }

        It 'Makes, changes and deletes records from the menus where they are clicked, the pointer of a host with it' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCDnsManagerWindow -Directory $Directory -OnShown {
                param($Ui)
                # What a menu shows, as its opening sets it.
                $Shown = {
                    param($Prefix)
                    $null = & $Ui.UpdateMenu -Prefix $Prefix
                    @(foreach ($Name in 'NewZone', 'NewHost', 'NewAlias', 'NewMail', 'NewOther', 'Delete', 'Properties') { if ($Ui["$Prefix$($Name)MenuItem"].IsVisible) { $Name } })
                }
                & $Shown 'tree' | Should -Be @('NewZone') -Because 'the domain makes zones'
                $null = & $Ui.SelectZone -Name 'corp.contoso.com'
                & $Shown 'tree' | Should -Be @('NewHost', 'NewAlias', 'NewMail', 'NewOther', 'Delete', 'Properties')
                $Ui.recordGrid.SelectedItem = $null
                & $Shown 'record' | Should -Be @('NewHost', 'NewAlias', 'NewMail', 'NewOther') -Because 'a click beside the records makes one'

                # New Host, with its pointer in the reverse zone.
                Invoke-Click $Ui.recordNewHostMenuItem
                $Window = $Ui.Dns.EditorWindow
                $Window.Title | Should -Be 'New Host'
                $Record = $Window.Tag.Ui
                @($Record.recordNameLabel.Text, $Record.recordDataLabel.Text, [bool]$Record.recordPtrCheckBox.IsVisible, [bool]$Record.recordPreferencePanel.IsVisible) | Should -Be @('Name (uses parent domain name if blank):', 'IP address:', $true, $false)
                $Record.recordNameTextBox.Text = 'www'
                $Record.recordFqdnTextBox.Text | Should -Be 'www.corp.contoso.com.'
                $Record.recordDataTextBox.Text = '10.0.1.80'
                $Record.recordPtrCheckBox.IsChecked = $true
                Invoke-Click $Record.recordOkButton
                $Window.IsVisible | Should -BeFalse
                $Ui.errorBannerTextBlock.Text | Should -Be 'Saved: www.corp.contoso.com A 10.0.1.80.'
                @($Ui.recordGrid.ItemsSource | Where-Object Name -EQ 'www').Data | Should -Be '10.0.1.80'
                (Get-OADUCDnsRecord -Directory $Directory -Zone '0.10.in-addr.arpa' -Name '80.1').Data | Should -Be 'www.corp.contoso.com.'

                # A refusal stays in the window: an alias would share the name of the host.
                Invoke-Click $Ui.recordNewAliasMenuItem
                $Window = $Ui.Dns.EditorWindow
                $Record = $Window.Tag.Ui
                $Record.recordDataLabel.Text | Should -Be 'Fully qualified domain name (FQDN) for target host:'
                $Record.recordNameTextBox.Text = 'www'
                $Record.recordDataTextBox.Text = 'fs01.corp.contoso.com'
                Invoke-Click $Record.recordOkButton
                $Window.IsVisible | Should -BeTrue
                $Record.recordErrorTextBlock.Text | Should -BeLike 'Not saved: *may not share its name*'
                $Window.Close()

                # Other New Records: the type chosen; a service location in a folder.
                $null = & $Ui.SelectZone -Name 'corp.contoso.com' -Folder '_tcp'
                Invoke-Click $Ui.recordNewOtherMenuItem
                $Record = $Ui.Dns.EditorWindow.Tag.Ui
                $Record.recordTypePanel.IsVisible | Should -BeTrue
                $Record.recordTypeComboBox.SelectedIndex = 6
                @([bool]$Record.recordServicePanel.IsVisible, $Record.recordNameLabel.Text) | Should -Be @($true, 'Service and protocol (_service._protocol):')
                $Record.recordNameTextBox.Text = '_sip'
                $Record.recordFqdnTextBox.Text | Should -Be '_sip._tcp.corp.contoso.com.' -Because 'made in the folder _tcp'
                $Record.recordDataTextBox.Text = 'sip.corp.contoso.com'
                $Record.recordPortUpDown.Value = 5060
                Invoke-Click $Record.recordOkButton
                @($Ui.recordGrid.ItemsSource | Where-Object Name -EQ '_sip').Data | Should -Be '[0][100][5060] sip.corp.contoso.com.'

                # Its properties: the host moved, its pointer with it; its name kept.
                $null = & $Ui.SelectZone -Name 'corp.contoso.com'
                $Ui.recordGrid.SelectedItem = @($Ui.recordGrid.ItemsSource | Where-Object Name -EQ 'www')[0]
                & $Shown 'record' | Should -Be @('Delete', 'Properties')
                Invoke-Click $Ui.recordPropertiesMenuItem
                $Window = $Ui.Dns.EditorWindow
                $Window.Title | Should -Be 'www.corp.contoso.com Properties'
                $Record = $Window.Tag.Ui
                @($Record.recordNameTextBox.IsReadOnly, $Record.recordDataTextBox.Text, $Record.recordPtrCheckBox.Content) | Should -Be @($true, '10.0.1.80', 'Update associated pointer (PTR) record')
                # Its Security page: the permissions of its node, inherited from the partition of the DNS.
                $Record.recordSecurityTab.IsVisible | Should -BeTrue
                $Record.recordTabs.SelectedItem = $Record.recordSecurityTab
                $Security = $Window.Tag.Security
                $Security.Owner.Text | Should -Be 'CORP\Domain Admins'
                @($Security.Grid.ItemsSource | Where-Object Principal -EQ 'CORP\Domain Admins').InheritedFrom | Should -Be 'corp.contoso.com/DomainDnsZones'
                $Record.recordTabs.SelectedItem = $Record.recordGeneralTab
                $Record.recordDataTextBox.Text = '10.0.1.81'
                $Record.recordTtlUpDown.Value = 600
                $Record.recordPtrCheckBox.IsChecked = $true
                Invoke-Click $Record.recordOkButton
                $Www = @(Get-OADUCDnsRecord -Directory $Directory -Zone 'corp.contoso.com' -Name 'www')
                @($Www.Count, $Www[0].Data, $Www[0].TimeToLive) | Should -Be @(1, '10.0.1.81', 600)
                @(Get-OADUCDnsRecord -Directory $Directory -Zone '0.10.in-addr.arpa' -Type PTR | Where-Object Target -EQ 'www.corp.contoso.com').Name | Should -Be '81.1'

                # The SOA is not deleted; the properties of the SOA are those of the zone.
                $Ui.recordGrid.SelectedItem = @($Ui.recordGrid.ItemsSource | Where-Object { $_.Kind -eq 'Record' -and $_.Item.Type -eq 'SOA' })[0]
                & $Shown 'record' | Should -Be @('Properties')

                # Delete, with the pointer of the host.
                $Ui.recordGrid.SelectedItem = @($Ui.recordGrid.ItemsSource | Where-Object Name -EQ 'www')[0]
                Invoke-Click $Ui.recordDeleteMenuItem
                $Action = $Ui.Dns.ActionWindow.Tag.Ui
                $Action.actionMessageTextBlock.Text | Should -Be 'Do you want to delete the record www.corp.contoso.com Host (A) 10.0.1.81 from the server?'
                @($Action.actionOptionCheckBox.IsVisible, $Action.actionOptionCheckBox.IsChecked) | Should -Be @($true, $true)
                Invoke-Click $Action.actionOkButton
                $Ui.errorBannerTextBlock.Text | Should -Be 'Deleted: www.corp.contoso.com A 10.0.1.81.'
                @($Ui.recordGrid.ItemsSource | Where-Object Name -EQ 'www') | Should -BeNullOrEmpty
                @(Get-OADUCDnsRecord -Directory $Directory -Zone '0.10.in-addr.arpa' -Type PTR | Where-Object Target -EQ 'www.corp.contoso.com') | Should -BeNullOrEmpty
                (Get-OADUCDnsRecord -Directory $Directory -Zone 'corp.contoso.com' -Type SOA).SerialNumber | Should -Be 218 -Because 'four changes of the zone'
            }
        }

        It 'Makes a zone, changes its properties and its SOA, deletes it; the zone of the domain kept' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCDnsManagerWindow -Directory $Directory -OnShown {
                param($Ui)
                $Root = @($Ui.dnsTreeView.ItemsSource)[0]
                $Ui.dnsTreeView.SelectedItem = $Root.Children[1]
                Invoke-Click $Ui.treeNewZoneMenuItem
                $Window = $Ui.Dns.EditorWindow
                $Zone = $Window.Tag.Ui
                @($Window.Title, $Zone.zoneReverseRadio.IsChecked, $Zone.zonePartitionComboBox.SelectedIndex) | Should -Be @('New Zone', $true, 1) -Because 'from the reverse lookup zones, replicated in the domain'
                $Zone.zoneSecurityTab.IsVisible | Should -BeFalse -Because 'a zone not made yet has no permissions'
                $Zone.zoneNetworkTextBox.Text = '10.0.2.0/24'
                $Zone.zoneReverseNameTextBox.Text | Should -Be '2.0.10.in-addr.arpa'
                Invoke-Click $Zone.zoneOkButton
                $Window.IsVisible | Should -BeFalse
                $Ui.nodeTitleTextBlock.Text | Should -Be '2.0.10.in-addr.arpa'
                $Ui.errorBannerTextBlock.Text | Should -Be 'Saved: 2.0.10.in-addr.arpa.'
                & $Ui.UpdateMenu -Prefix 'tree' | Out-Null
                @($Ui.treeNewHostMenuItem.Header, $Ui.treeNewMailMenuItem.IsVisible) | Should -Be @('New Pointer (PTR)...', $false) -Because 'a reverse zone has pointers'

                Invoke-Click $Ui.treePropertiesMenuItem
                $Window = $Ui.Dns.EditorWindow
                $Zone = $Window.Tag.Ui
                @($Window.Title, $Zone.zoneSerialTextBlock.Text, $Zone.zonePrimaryTextBox.Text, $Zone.zoneNameServersTextBlock.Text) | Should -Be @(
                    '2.0.10.in-addr.arpa Properties', 'Serial number: 1', 'dc01.corp.contoso.com', 'Name servers: dc01.corp.contoso.com')
                # Its Security page: the entries it inherits from the partition of the DNS.
                $Zone.zoneTabs.SelectedItem = $Zone.zoneSecurityTab
                $Security = $Window.Tag.Security
                @($Security.Grid.ItemsSource).Count | Should -Be 5 -Because 'the entries of the partition of the DNS'
                $Security.Owner.Text | Should -Be 'CORP\Domain Admins'
                $Zone.zoneTabs.SelectedItem = $Zone.zoneGeneralTab
                $Zone.zoneNoRefreshUpDown.IsEnabled | Should -BeFalse -Because 'the aging is off'
                $Zone.zoneAgingCheckBox.IsChecked = $true
                $Zone.zoneNoRefreshUpDown.IsEnabled | Should -BeTrue
                $Zone.zoneNoRefreshUpDown.Value = 72
                $Zone.zoneUpdateComboBox.SelectedIndex = 2
                $Zone.zoneSoaMinimumUpDown.Value = 600
                Invoke-Click $Zone.zoneOkButton
                $Changed = @(Get-OADUCDnsZone -Directory $Directory -Name '2.0.10.in-addr.arpa')[0]
                @($Changed.AgingEnabled, $Changed.NoRefreshInterval, $Changed.DynamicUpdate) | Should -Be @($true, 72, 'None')
                $Soa = Get-OADUCDnsRecord -Directory $Directory -Zone '2.0.10.in-addr.arpa' -Type SOA
                @($Soa.SerialNumber, $Soa.MinimumTimeToLive) | Should -Be @(2, 600)

                # The zone of the domain is not deleted here.
                $null = & $Ui.SelectZone -Name 'corp.contoso.com'
                Invoke-Click $Ui.treeDeleteMenuItem
                $Ui.Dns.ActionWindow | Should -BeNullOrEmpty
                $Ui.errorBannerTextBlock.Text | Should -BeLike 'The zone corp.contoso.com is what the domain needs to work*'

                $null = & $Ui.SelectZone -Name '2.0.10.in-addr.arpa'
                Invoke-Click $Ui.treeDeleteMenuItem
                $Action = $Ui.Dns.ActionWindow.Tag.Ui
                $Action.actionOptionCheckBox.IsVisible | Should -BeFalse
                Invoke-Click $Action.actionOkButton
                $Ui.errorBannerTextBlock.Text | Should -Be 'Deleted: 2.0.10.in-addr.arpa.'
                @(@($Ui.dnsTreeView.ItemsSource)[0].Children[1].Children.Header) | Should -Be @('0.10.in-addr.arpa')
            }
        }

        It 'Delegates the control of a zone, and of the zones of the domain, with the tasks of the DNS only; the console of the delegation says it' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCDnsManagerWindow -Directory $Directory -OnShown {
                param($Ui)
                $null = & $Ui.UpdateMenu -Prefix 'tree'
                $Ui.treeDelegateMenuItem.IsVisible | Should -BeTrue -Because 'the zones of the partition of the domain'
                Invoke-Click $Ui.treeDelegateMenuItem
                @($Ui.Dns.ActionWindow.Tag.Tasks.Keys) | Should -Be @('ManageDnsZones')
                $Ui.Dns.ActionWindow.Close()
                $null = & $Ui.SelectZone -Name 'corp.contoso.com'
                $null = & $Ui.UpdateMenu -Prefix 'tree'
                $Ui.treeDelegateMenuItem.IsVisible | Should -BeTrue
                Invoke-Click $Ui.treeDelegateMenuItem
                $Window = $Ui.Dns.ActionWindow
                $Window.Title | Should -Be 'Delegation of Control: corp.contoso.com'
                $State = $Window.Tag
                $State.Ui.delegationMessageTextBlock.Text | Should -Be 'Delegate the control of corp.contoso.com/DomainDnsZones/MicrosoftDNS/corp.contoso.com to the users or groups below, for the tasks of the DNS checked.'
                @($State.Tasks.Keys) | Should -Be @('ManageDnsRecords', 'ManageDnsZone') -Because 'a zone has the tasks of the DNS only'
                @($State.Ui.delegationRoleBorder.IsVisible, $State.Ui.delegationLapsTextBlock.IsVisible) | Should -Be @($false, $false) -Because 'no role on a zone'
                $State.Tasks['ManageDnsRecords'].IsChecked = $true
                Invoke-Click $State.Ui.delegationAddButton
                $Select = $State.SelectWindow.Tag
                $Select.Ui.selectSearchTextBox.Text = 'GG-Paris'
                Invoke-OADUCSelectObjectFind -State $Select
                $Select.Ui.selectGrid.SelectedItems.Add(@($Select.Ui.selectGrid.ItemsSource)[0])
                Invoke-Click $Select.Ui.selectOkButton
                Invoke-Click $State.Ui.delegationOkButton
                $Window.IsVisible | Should -BeFalse
                $Ui.errorBannerTextBlock.Text | Should -Be 'The control of corp.contoso.com is delegated.'
            }
            @(Get-OADUCDelegation -Directory $Directory -Identity 'DC=corp.contoso.com,CN=MicrosoftDNS,DC=DomainDnsZones,DC=corp,DC=contoso,DC=com' | ForEach-Object { "$($_.Principal) $($_.Task) $($_.State)" }) | Should -Be @('CORP\GG-Paris-Helpdesk ManageDnsRecords Granted')
            Start-OADUCDelegationConsole -Directory $Directory -OnShown {
                param($Ui)
                & $Ui.ShowView 'Assignments'
                @($Ui.assignmentGrid.ItemsSource | Where-Object Container -Like '*MicrosoftDNS*' | ForEach-Object { "$($_.Container) | $($_.Account) | $($_.Kind) | $($_.State)" }) | Should -Be @(
                    'corp.contoso.com/DomainDnsZones/MicrosoftDNS/corp.contoso.com | CORP\GG-Paris-Helpdesk | Task | Granted')
            }
        }

        It 'Opens on a zone, speaks French, and says when the domain has no zone' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            try {
                Start-OADUCDnsManagerWindow -Directory $Directory -Zone 'corp.contoso.com' -Language 'fr-FR' -OnShown {
                    param($Ui)
                    $Ui.Window.Title | Should -Be 'Gestionnaire DNS'
                    $Ui.nodeTitleTextBlock.Text | Should -Be 'corp.contoso.com'
                    @(@($Ui.dnsTreeView.ItemsSource)[0].Children.Header) | Should -Be @('Zones de recherche directe', "Zones de recherche invers`u{E9}e")
                    @($Ui.recordGrid.ItemsSource | Where-Object Name -EQ 'fs01').Type | Should -Be "H`u{F4}te (A)"
                    @($Ui.recordGrid.Columns.Header) | Should -Be @('Nom', 'Type', "Donn`u{E9}es", 'Horodateur')
                    @($Ui.treeNewHostMenuItem.Header, $Ui.treeNewOtherMenuItem.Header) | Should -Be @("Nouvel h`u{F4}te (A ou AAAA)...", 'Nouveaux autres enregistrements...')
                    Invoke-Click $Ui.treeNewHostMenuItem
                    $Record = $Ui.Dns.EditorWindow.Tag.Ui
                    @($Ui.Dns.EditorWindow.Title, $Record.recordDataLabel.Text, $Record.recordPtrCheckBox.Content) | Should -Be @("Nouvel h`u{F4}te", 'Adresse IP :', "Cr`u{E9}er un pointeur d'enregistrement PTR associ`u{E9}")
                    $Ui.Dns.EditorWindow.Close()
                }
            } finally { $null = Set-OADUCLanguage -Language 'en-US' }
            $Empty = Import-OADUCDirectory -Path (Join-Path $PSScriptRoot 'OADUC.PasswordPolicy.sample.json')
            Start-OADUCDnsManagerWindow -Directory $Empty -OnShown {
                param($Ui)
                @(@($Ui.dnsTreeView.ItemsSource)[0].Children | ForEach-Object { $_.Children.Count }) | Should -Be @(0, 0)
                $Ui.rowEmptyTextBlock.IsVisible | Should -BeTrue
            }
        }
    }

    Describe 'DHCP window' -Skip:$AvaloniaMissing {
        BeforeAll {
            # The actions a menu of the DHCP console shows, as its opening sets them.
            $DhcpActions = 'NewScope', 'NewExclusion', 'NewReservation', 'AddReservation', 'NewPolicy', 'NewDefinition', 'NewClass', 'Options', 'Activate', 'Deactivate', 'EnablePolicy', 'DisablePolicy', 'MoveUp', 'MoveDown', 'Credential', 'Authorize', 'Unauthorize', 'Delete', 'Properties'
        }

        It 'Shows the DHCP servers of the domain, their scopes, pools, leases, reservations and options as the DHCP console does' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCDhcpManagerWindow -Directory $Directory -OnShown {
                param($Ui)
                $Ui.Window.Title | Should -Be 'DHCP'
                $Root = @($Ui.dhcpTreeView.ItemsSource)[0]
                $Root.Header | Should -Be 'DHCP - corp.contoso.com'
                @($Root.Children.Header) | Should -Be @('dhcp01.corp.contoso.com', 'http://kea01.corp.contoso.com:8000/')
                @($Ui.dhcpGrid.Columns | Where-Object IsVisible | ForEach-Object Header) | Should -Be @('Name', 'Kind', 'Version', 'Source')
                @($Ui.dhcpGrid.ItemsSource | ForEach-Object { "$($_.Name) | $($_.Column2) | $($_.Column3)" }) | Should -Be @(
                    'dhcp01.corp.contoso.com | Windows Server 2025 (10.0) | in memory (Windows)', 'http://kea01.corp.contoso.com:8000/ | Kea 2.6.3 | in memory (Kea)')
                $Ui.rowCountTextBlock.Text | Should -Be '2 item(s)'

                # A server: its scopes, an inactive one greyed, its server options, policies, option
                # definitions and classes.
                $null = & $Ui.SelectPath @{ Kind = 'Server'; Server = 'dhcp01.corp.contoso.com' }
                @($Ui.dhcpGrid.Columns | Where-Object IsVisible | ForEach-Object Header) | Should -Be @('Name', 'State', 'Address range', 'Description')
                @($Ui.dhcpGrid.ItemsSource | ForEach-Object { "$($_.Name) | $($_.Column1) | $($_.Column2) | $($_.Column3) | $($_.Opacity)" }) | Should -Be @(
                    'Scope [10.0.1.0] Paris - Workstations | Active | 10.0.1.50 - 10.0.1.250 | Floors 1 to 3 | 1'
                    'Scope [10.0.2.0] Paris - Guests | Inactive | 10.0.2.10 - 10.0.2.200 |  | 0.55'
                    'Server Options |  |  |  | 1'
                    'Policies |  |  |  | 1'
                    'Option Definitions |  |  |  | 1'
                    'User and Vendor Classes |  |  |  | 1')

                # A scope: its folders, opened from the list.
                $null = & $Ui.SelectPath @{ Kind = 'Scope'; Server = 'dhcp01.corp.contoso.com'; ScopeId = '10.0.1.0' }
                $Ui.nodeTitleTextBlock.Text | Should -Be 'Scope [10.0.1.0] Paris - Workstations'
                $Ui.nodePathTextBlock.Text | Should -Be 'dhcp01.corp.contoso.com - 10.0.1.0/24 - Lease duration: 8 day(s) - Active'
                @($Ui.dhcpGrid.ItemsSource.Name) | Should -Be @('Address Pool', 'Address Leases', 'Reservations', 'Scope Options', 'Policies')
                & $Ui.OpenRow @($Ui.dhcpGrid.ItemsSource)[0]
                $Ui.nodeTitleTextBlock.Text | Should -Be 'Address Pool'
                @($Ui.dhcpGrid.ItemsSource | ForEach-Object { "$($_.Kind) $($_.Name) - $($_.Column1)" }) | Should -Be @('Range 10.0.1.50 - 10.0.1.250', 'Exclusion 10.0.1.200 - 10.0.1.219')

                # Its leases: a reservation without a lease, an expired lease and a declined address greyed.
                $null = & $Ui.SelectPath @{ Kind = 'Leases'; Server = 'dhcp01.corp.contoso.com'; ScopeId = '10.0.1.0' }
                @($Ui.dhcpGrid.Columns | Where-Object IsVisible | ForEach-Object Header) | Should -Be @('Client IP Address', 'Name', 'Lease Expiration', 'Unique ID')
                $Leases = @($Ui.dhcpGrid.ItemsSource)
                @($Leases.Name) | Should -Be @('10.0.1.60', '10.0.1.61', '10.0.1.101', '10.0.1.102', '10.0.1.103', '10.0.1.104')
                @($Leases | Where-Object Name -EQ '10.0.1.61').Column2 | Should -Be 'Reservation (inactive)'
                @($Leases | Where-Object Name -EQ '10.0.1.103').Column2 | Should -BeLike '* (expired)'
                @($Leases | Where-Object Name -EQ '10.0.1.104').Column2 | Should -Be 'Declined (BAD_ADDRESS)'
                @($Leases | Where-Object Opacity -LT 1 | ForEach-Object Name) | Should -Be @('10.0.1.103', '10.0.1.104')

                # Its reservations, a reservation and its options; the options of the scope and the server.
                $null = & $Ui.SelectPath @{ Kind = 'Reservations'; Server = 'dhcp01.corp.contoso.com'; ScopeId = '10.0.1.0' }
                @($Ui.dhcpGrid.ItemsSource | ForEach-Object { "$($_.Name) | $($_.Column1) | $($_.Column2) | $($_.Column3)" }) | Should -Be @(
                    '10.0.1.60 | par-prn-001 | 00-15-5d-01-02-60 | Printer, 2nd floor', '10.0.1.61 | par-prn-002 | 00-15-5d-01-02-61 | Printer, 3rd floor')
                & $Ui.OpenRow @($Ui.dhcpGrid.ItemsSource)[0]
                $Ui.nodeTitleTextBlock.Text | Should -Be '[10.0.1.60] par-prn-001'
                @($Ui.dhcpGrid.ItemsSource | ForEach-Object { "$($_.Name) | $($_.Column1) | $($_.Column2)" }) | Should -Be @('015 DNS Domain Name | Standard | print.corp.contoso.com')
                $null = & $Ui.SelectPath @{ Kind = 'ScopeOptions'; Server = 'dhcp01.corp.contoso.com'; ScopeId = '10.0.1.0' }
                @($Ui.dhcpGrid.Columns | Where-Object IsVisible | ForEach-Object Header) | Should -Be @('Option Name', 'Vendor', 'Value', 'Class', 'Policy Name')
                @($Ui.dhcpGrid.ItemsSource | ForEach-Object { "$($_.Name) | $($_.Column1) | $($_.Column2)" }) | Should -Be @('003 Router | Standard | 10.0.1.1')
                $null = & $Ui.SelectPath @{ Kind = 'ServerOptions'; Server = 'dhcp01.corp.contoso.com' }
                @($Ui.dhcpGrid.ItemsSource | ForEach-Object { "$($_.Name) | $($_.Column2)" }) | Should -Be @('006 DNS Servers | 10.0.0.10, 10.0.0.11', '015 DNS Domain Name | corp.contoso.com')

                # Refresh: the node shown stays.
                & $Ui.Refresh
                $Ui.nodeTitleTextBlock.Text | Should -Be 'Server Options'
                $Ui.errorBannerTextBlock.Text | Should -BeLike 'The DHCP servers are read again, at *'
                $Ui.demoBanner.IsVisible | Should -BeFalse
            }
        }

        It 'Makes a scope, changes it, deactivates and activates it, excludes addresses and deletes it from the menus where they are clicked' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCDhcpManagerWindow -Directory $Directory -OnShown {
                param($Ui)
                $Shown = { param($Prefix) $null = & $Ui.UpdateMenu -Prefix $Prefix; @(foreach ($Name in $DhcpActions) { if ($Ui["$Prefix$($Name)MenuItem"].IsVisible) { $Name } }) }
                & $Shown 'tree' | Should -Be @('Authorize') -Because 'the domain authorizes the DHCP servers of Windows'
                $null = & $Ui.SelectPath @{ Kind = 'Server'; Server = 'dhcp01.corp.contoso.com' }
                & $Shown 'tree' | Should -Be @('NewScope', 'Unauthorize')
                $Ui.dhcpGrid.SelectedItem = $null
                & $Shown 'row' | Should -Be @('NewScope', 'Unauthorize') -Because 'a click beside the scopes'

                # New Scope: its network from its range and length; a refusal stays in the window.
                Invoke-Click $Ui.rowNewScopeMenuItem
                $Window = $Ui.Dhcp.EditorWindow
                $Window.Title | Should -Be 'New Scope'
                $Scope = $Window.Tag.Ui
                @($Scope.scopeLengthUpDown.Value, $Scope.scopeMaskTextBox.Text, $Scope.scopeDaysUpDown.Value, $Scope.scopeActiveCheckBox.IsVisible) | Should -Be @(24, '255.255.255.0', 8, $true)
                $Scope.scopeStartTextBox.Text = '10.0.4.10'
                $Scope.scopeEndTextBox.Text = '10.0.4.99'
                $Scope.scopeNetworkTextBlock.Text | Should -Be 'Network: 10.0.4.0/24'
                Invoke-Click $Scope.scopeOkButton
                $Window.IsVisible | Should -BeTrue
                $Scope.scopeErrorTextBlock.Text | Should -Be 'Not saved: The name of the scope is required.'
                $Scope.scopeNameTextBox.Text = 'Paris - Printers'
                $Scope.scopeExclusionTextBox.Text = '10.0.4.50 - 10.0.4.59'
                $Scope.scopeDaysUpDown.Value = 2
                Invoke-Click $Scope.scopeOkButton
                $Window.IsVisible | Should -BeFalse
                $Ui.errorBannerTextBlock.Text | Should -Be 'Saved: Scope [10.0.4.0] Paris - Printers.'
                $Ui.nodePathTextBlock.Text | Should -Be 'dhcp01.corp.contoso.com - 10.0.4.0/24 - Lease duration: 2 day(s) - Active'
                $Server = @($Ui.Dhcp.Servers)[0]
                $Made = $Server.FindScope('10.0.4.0')
                @($Made.StartRange, $Made.EndRange, "$($Made.Exclusions)", $Made.State) | Should -Be @('10.0.4.10', '10.0.4.99', '10.0.4.50 - 10.0.4.59', 'Active')

                # Its properties: its network kept; deactivated.
                & $Shown 'tree' | Should -Be @('NewReservation', 'Deactivate', 'Delete', 'Properties')
                Invoke-Click $Ui.treePropertiesMenuItem
                $Window = $Ui.Dhcp.EditorWindow
                $Window.Title | Should -Be 'Scope [10.0.4.0] Paris - Printers Properties'
                $Scope = $Window.Tag.Ui
                @($Scope.scopeLengthUpDown.IsEnabled, $Scope.scopeNetworkTextBlock.Text, $Scope.scopeExclusionTextBox.Text) | Should -Be @($false, 'Network: 10.0.4.0/24', '10.0.4.50 - 10.0.4.59')
                $Scope.scopeDescriptionTextBox.Text = 'Printers of the 4th floor'
                $Scope.scopeActiveCheckBox.IsChecked = $false
                Invoke-Click $Scope.scopeOkButton
                $Ui.nodePathTextBlock.Text | Should -BeLike '* - Inactive'
                @($Server.FindScope('10.0.4.0').Description, $Server.FindScope('10.0.4.0').State) | Should -Be @('Printers of the 4th floor', 'Inactive')
                & $Shown 'tree' | Should -Be @('NewReservation', 'Activate', 'Delete', 'Properties')
                Invoke-Click $Ui.treeActivateMenuItem
                $Ui.errorBannerTextBlock.Text | Should -Be 'Scope [10.0.4.0] Paris - Printers: Active.'
                $Server.FindScope('10.0.4.0').State | Should -Be 'Active'

                # Its address pool: New Exclusion Range, then one deleted.
                $null = & $Ui.SelectPath @{ Kind = 'Pool'; Server = 'dhcp01.corp.contoso.com'; ScopeId = '10.0.4.0' }
                $Ui.dhcpGrid.SelectedItem = $null
                & $Shown 'row' | Should -Be @('NewExclusion')
                Invoke-Click $Ui.rowNewExclusionMenuItem
                $Window = $Ui.Dhcp.EditorWindow
                $Window.Title | Should -Be 'Add Exclusion'
                $Field = $Window.Tag.Ui
                @($Field.fieldFirstTextBlock.Text, $Field.fieldFirstTextBox.Text, $Field.fieldSecondTextBlock.Text) | Should -Be @('Start IP address:', '10.0.4.', 'End IP address:')
                $Field.fieldFirstTextBox.Text = '10.0.4.60'
                $Field.fieldSecondTextBox.Text = '10.0.4.69'
                Invoke-Click $Field.fieldOkButton
                $Window.IsVisible | Should -BeFalse
                $Ui.errorBannerTextBlock.Text | Should -Be 'Excluded: 10.0.4.60 - 10.0.4.69.'
                @($Ui.dhcpGrid.ItemsSource | ForEach-Object { "$($_.Kind) $($_.Name)" }) | Should -Be @('Range 10.0.4.10', 'Exclusion 10.0.4.50', 'Exclusion 10.0.4.60')
                $Ui.dhcpGrid.SelectedItem = @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ '10.0.4.50')[0]
                & $Shown 'row' | Should -Be @('NewExclusion', 'Delete')
                Invoke-Click $Ui.rowDeleteMenuItem
                $Action = $Ui.Dhcp.ActionWindow.Tag.Ui
                $Action.actionMessageTextBlock.Text | Should -Be 'Do you want to delete the exclusion range 10.0.4.50 - 10.0.4.59? Its addresses are given again.'
                Invoke-Click $Action.actionOkButton
                $Ui.errorBannerTextBlock.Text | Should -Be 'Deleted: 10.0.4.50 - 10.0.4.59.'
                "$($Server.FindScope('10.0.4.0').Exclusions)" | Should -Be '10.0.4.60 - 10.0.4.69'

                # Delete the scope, from the tree: the server shown.
                $null = & $Ui.SelectPath @{ Kind = 'Scope'; Server = 'dhcp01.corp.contoso.com'; ScopeId = '10.0.4.0' }
                Invoke-Click $Ui.treeDeleteMenuItem
                $Action = $Ui.Dhcp.ActionWindow.Tag.Ui
                $Action.actionMessageTextBlock.Text | Should -Be 'Do you want to delete the scope Scope [10.0.4.0] Paris - Printers? Its reservations, leases and options are deleted with it, and its clients get no address from it anymore.'
                Invoke-Click $Action.actionOkButton
                $Ui.errorBannerTextBlock.Text | Should -Be 'Deleted: Scope [10.0.4.0] Paris - Printers.'
                $Ui.nodeTitleTextBlock.Text | Should -Be 'dhcp01.corp.contoso.com'
                $Server.FindScope('10.0.4.0') | Should -BeNullOrEmpty
            }
        }

        It 'Adds a reservation from a lease, changes it, configures the options of each level and deletes them' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCDhcpManagerWindow -Directory $Directory -OnShown {
                param($Ui)
                $Shown = { param($Prefix) $null = & $Ui.UpdateMenu -Prefix $Prefix; @(foreach ($Name in $DhcpActions) { if ($Ui["$Prefix$($Name)MenuItem"].IsVisible) { $Name } }) }
                $Server = @($Ui.Dhcp.Servers)[0]

                # Add to Reservation: the lease of a workstation.
                $null = & $Ui.SelectPath @{ Kind = 'Leases'; Server = 'dhcp01.corp.contoso.com'; ScopeId = '10.0.1.0' }
                & $Shown 'tree' | Should -BeNullOrEmpty -Because 'the leases are made by the clients'
                $Ui.dhcpGrid.SelectedItem = @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ '10.0.1.101')[0]
                & $Shown 'row' | Should -Be @('AddReservation', 'Delete')
                Invoke-Click $Ui.rowAddReservationMenuItem
                $Window = $Ui.Dhcp.EditorWindow
                $Window.Title | Should -Be 'New Reservation'
                $Reservation = $Window.Tag.Ui
                @($Reservation.reservationNameTextBox.Text, $Reservation.reservationAddressTextBox.Text, $Reservation.reservationClientTextBox.Text, $Reservation.reservationTypePanel.IsVisible) | Should -Be @(
                    'par-ws-001', '10.0.1.101', '00-15-5d-01-01-01', $true)
                Invoke-Click $Reservation.reservationOkButton
                $Window.IsVisible | Should -BeFalse
                $Ui.errorBannerTextBlock.Text | Should -Be 'Saved: [10.0.1.101] par-ws-001.'

                # A refusal stays in the window: an address reserved already.
                $null = & $Ui.SelectPath @{ Kind = 'Reservations'; Server = 'dhcp01.corp.contoso.com'; ScopeId = '10.0.1.0' }
                @($Ui.dhcpGrid.ItemsSource.Name) | Should -Be @('10.0.1.60', '10.0.1.61', '10.0.1.101')
                Invoke-Click $Ui.treeNewReservationMenuItem
                $Reservation = $Ui.Dhcp.EditorWindow.Tag.Ui
                $Reservation.reservationAddressTextBox.Text | Should -Be '10.0.1.'
                $Reservation.reservationNameTextBox.Text = 'par-prn-003'
                $Reservation.reservationAddressTextBox.Text = '10.0.1.60'
                $Reservation.reservationClientTextBox.Text = '00-15-5d-01-02-63'
                Invoke-Click $Reservation.reservationOkButton
                $Ui.Dhcp.EditorWindow.IsVisible | Should -BeTrue
                $Reservation.reservationErrorTextBlock.Text | Should -BeLike 'Not saved: *'
                $Ui.Dhcp.EditorWindow.Close()

                # Its properties, then its options.
                $Ui.dhcpGrid.SelectedItem = @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ '10.0.1.101')[0]
                & $Shown 'row' | Should -Be @('NewReservation', 'Options', 'Delete', 'Properties')
                Invoke-Click $Ui.rowPropertiesMenuItem
                $Window = $Ui.Dhcp.EditorWindow
                $Window.Title | Should -Be '[10.0.1.101] par-ws-001 Properties'
                $Window.Tag.Ui.reservationDescriptionTextBox.Text = 'Workstation, 1st floor'
                Invoke-Click $Window.Tag.Ui.reservationOkButton
                @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ '10.0.1.101').Column3 | Should -Be 'Workstation, 1st floor'
                $Ui.dhcpGrid.SelectedItem = @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ '10.0.1.101')[0]
                Invoke-Click $Ui.rowOptionsMenuItem
                $Window = $Ui.Dhcp.EditorWindow
                $Window.Title | Should -Be 'Configure Options'
                $Option = $Window.Tag.Ui
                $Option.optionLevelTextBlock.Text | Should -Be 'Reservation [10.0.1.101] par-ws-001 of Scope [10.0.1.0] Paris - Workstations'
                $Option.optionComboBox.SelectedIndex = @($Option.optionComboBox.ItemsSource).IndexOf('003 Router')
                $Option.optionTypeTextBlock.Text | Should -BeLike 'Value: *'
                Invoke-Click $Option.optionOkButton
                $Option.optionErrorTextBlock.Text | Should -Be 'Give a value to the option.'
                $Option.optionValueTextBox.Text = '10.0.1.254'
                Invoke-Click $Option.optionOkButton
                $Window.IsVisible | Should -BeFalse
                $Ui.errorBannerTextBlock.Text | Should -Be 'Saved: 003 Router.'

                # The reservation opened: its option, deleted; then the reservation, from the tree.
                $null = & $Ui.SelectPath @{ Kind = 'Reservation'; Server = 'dhcp01.corp.contoso.com'; ScopeId = '10.0.1.0'; Reservation = '10.0.1.101' }
                @($Ui.dhcpGrid.ItemsSource | ForEach-Object { "$($_.Name) | $($_.Column1) | $($_.Column2)" }) | Should -Be @('003 Router | Standard | 10.0.1.254')
                & $Shown 'tree' | Should -Be @('Options', 'Delete', 'Properties')
                $Ui.dhcpGrid.SelectedItem = @($Ui.dhcpGrid.ItemsSource)[0]
                & $Shown 'row' | Should -Be @('Options', 'Delete', 'Properties')
                Invoke-Click $Ui.rowDeleteMenuItem
                $Action = $Ui.Dhcp.ActionWindow.Tag.Ui
                $Action.actionMessageTextBlock.Text | Should -Be 'Do you want to delete the option 003 Router?'
                Invoke-Click $Action.actionOkButton
                $Ui.errorBannerTextBlock.Text | Should -Be 'Deleted: 003 Router.'
                @($Ui.dhcpGrid.ItemsSource) | Should -BeNullOrEmpty
                Invoke-Click $Ui.treeDeleteMenuItem
                $Action = $Ui.Dhcp.ActionWindow.Tag.Ui
                $Action.actionMessageTextBlock.Text | Should -Be 'Do you want to delete the reservation [10.0.1.101] par-ws-001?'
                Invoke-Click $Action.actionOkButton
                $Ui.nodeTitleTextBlock.Text | Should -Be 'Reservations' -Because 'the folder of the reservation deleted'
                @($Ui.dhcpGrid.ItemsSource.Name) | Should -Be @('10.0.1.60', '10.0.1.61')

                # A server option changed from its properties; a lease deleted.
                $null = & $Ui.SelectPath @{ Kind = 'ServerOptions'; Server = 'dhcp01.corp.contoso.com' }
                $Ui.dhcpGrid.SelectedItem = @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ '015 DNS Domain Name')[0]
                Invoke-Click $Ui.rowPropertiesMenuItem
                $Window = $Ui.Dhcp.EditorWindow
                $Option = $Window.Tag.Ui
                @($Window.Title, $Option.optionComboBox.IsEnabled, $Option.optionValueTextBox.Text, $Option.optionLevelTextBlock.Text) | Should -Be @(
                    '015 DNS Domain Name Properties', $false, 'corp.contoso.com', 'Server options of dhcp01.corp.contoso.com')
                $Option.optionValueTextBox.Text = 'paris.corp.contoso.com'
                Invoke-Click $Option.optionOkButton
                @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ '015 DNS Domain Name').Column2 | Should -Be 'paris.corp.contoso.com'
                $null = & $Ui.SelectPath @{ Kind = 'Leases'; Server = 'dhcp01.corp.contoso.com'; ScopeId = '10.0.1.0' }
                $Ui.dhcpGrid.SelectedItem = @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ '10.0.1.103')[0]
                Invoke-Click $Ui.rowDeleteMenuItem
                $Action = $Ui.Dhcp.ActionWindow.Tag.Ui
                $Action.actionMessageTextBlock.Text | Should -Be 'Do you want to delete the lease of 10.0.1.103 par-ws-003.corp.contoso.com? Its address is free again.'
                Invoke-Click $Action.actionOkButton
                @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ '10.0.1.103') | Should -BeNullOrEmpty
                @($Server.ReadLeases($Server.FindScope('10.0.1.0')) | Where-Object IPAddress -EQ '10.0.1.103') | Should -BeNullOrEmpty
            }
        }

        It 'Makes the policies of a scope and of the server, their options; moves, disables and deletes them; defines an option and a class' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCDhcpManagerWindow -Directory $Directory -OnShown {
                param($Ui)
                $Shown = { param($Prefix) $null = & $Ui.UpdateMenu -Prefix $Prefix; @(foreach ($Name in $DhcpActions) { if ($Ui["$Prefix$($Name)MenuItem"].IsVisible) { $Name } }) }
                $Server = @($Ui.Dhcp.Servers)[0]
                $Scope = $Server.FindScope('10.0.1.0')

                # The classes of the server of Windows: a user class added; a refusal stays in the window.
                $null = & $Ui.SelectPath @{ Kind = 'Classes'; Server = 'dhcp01.corp.contoso.com' }
                $Ui.nodeTitleTextBlock.Text | Should -Be 'User and Vendor Classes'
                @($Ui.dhcpGrid.Columns | Where-Object IsVisible | ForEach-Object Header) | Should -Be @('Class Name', 'Type', 'Data', 'Description')
                @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ 'Microsoft Windows 2000 Options' | ForEach-Object { "$($_.Column1) | $($_.Column2)" }) | Should -Be 'Vendor class | MSFT 5.0'
                $Ui.dhcpGrid.SelectedItem = $null
                & $Shown 'row' | Should -Be @('NewClass')
                Invoke-Click $Ui.rowNewClassMenuItem
                $Window = $Ui.Dhcp.EditorWindow
                $Window.Title | Should -Be 'New Class'
                $Class = $Window.Tag.Ui
                $Class.classNameTextBox.Text = 'IP Phones'
                Invoke-Click $Class.classOkButton
                $Class.classErrorTextBlock.Text | Should -Be 'Not saved: Give what the clients of the class send.'
                $Class.classDataTextBox.Text = 'PHONE'
                Invoke-Click $Class.classOkButton
                $Window.IsVisible | Should -BeFalse
                $Ui.errorBannerTextBlock.Text | Should -Be 'Saved: IP Phones.'
                @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ 'IP Phones' | ForEach-Object { "$($_.Column1) | $($_.Column2)" }) | Should -Be 'User class | PHONE'
                $Ui.dhcpGrid.SelectedItem = @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ 'IP Phones')[0]
                & $Shown 'row' | Should -Be @('NewClass', 'Delete', 'Properties')
                Invoke-Click $Ui.rowPropertiesMenuItem
                $Class = $Ui.Dhcp.EditorWindow.Tag.Ui
                @($Class.classNameTextBox.IsEnabled, $Class.classDataTextBox.Text, $Class.classHexTextBlock.Text) | Should -Be @($false, 'PHONE', 'In hexadecimal: 50-48-4f-4e-45')
                $Class.classDescriptionTextBox.Text = 'The phones of the floors'
                Invoke-Click $Class.classOkButton
                @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ 'IP Phones').Column3 | Should -Be 'The phones of the floors'

                # The definitions of the options: a standard one kept, one of its own added.
                $null = & $Ui.SelectPath @{ Kind = 'Definitions'; Server = 'dhcp01.corp.contoso.com' }
                @($Ui.dhcpGrid.Columns | Where-Object IsVisible | ForEach-Object Header) | Should -Be @('Option Name', 'Data Type', 'Vendor Class', 'Origin', 'Description')
                @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ '006 DNS Servers' | ForEach-Object { "$($_.Column1) | $($_.Column2) | $($_.Column3)" }) | Should -Be 'IP address, one or more | Standard | Standard'
                $Ui.dhcpGrid.SelectedItem = @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ '006 DNS Servers')[0]
                & $Shown 'row' | Should -Be @('NewDefinition', 'Properties') -Because 'a standard option keeps its definition'
                $Ui.dhcpGrid.SelectedItem = $null
                Invoke-Click $Ui.rowNewDefinitionMenuItem
                $Window = $Ui.Dhcp.EditorWindow
                $Definition = $Window.Tag.Ui
                @($Window.Title, $Definition.definitionTypeComboBox.SelectedItem, $Definition.definitionVendorPanel.IsVisible, $Definition.definitionDefaultPanel.IsVisible) | Should -Be @('New Option Definition', 'String', $true, $true)
                $Definition.definitionCodeUpDown.Value | Should -BeGreaterOrEqual 224
                $Definition.definitionCodeUpDown.Value = 252
                $Definition.definitionNameTextBox.Text = 'WPAD'
                $Definition.definitionDescriptionTextBox.Text = 'Proxy autodiscovery'
                Invoke-Click $Definition.definitionOkButton
                $Window.IsVisible | Should -BeFalse
                $Ui.errorBannerTextBlock.Text | Should -Be 'Saved: 252 WPAD.'
                @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ '252 WPAD' | ForEach-Object { "$($_.Column1) | $($_.Column2) | $($_.Column3) | $($_.Column4)" }) | Should -Be 'Text | Standard | Custom | Proxy autodiscovery'

                # Configure Options of the server: the option defined, a vendor option of Microsoft, an
                # option of a user class.
                $null = & $Ui.SelectPath @{ Kind = 'ServerOptions'; Server = 'dhcp01.corp.contoso.com' }
                Invoke-Click $Ui.treeOptionsMenuItem
                $Option = $Ui.Dhcp.EditorWindow.Tag.Ui
                @($Option.optionVendorPanel.IsVisible, $Option.optionUserPanel.IsVisible) | Should -Be @($true, $true)
                @($Option.optionUserComboBox.ItemsSource) | Should -Contain 'IP Phones'
                $Option.optionComboBox.SelectedIndex = @($Option.optionComboBox.ItemsSource).IndexOf('252 WPAD')
                $Option.optionValueTextBox.Text = 'http://wpad.corp.contoso.com/wpad.dat'
                Invoke-Click $Option.optionOkButton
                $Ui.errorBannerTextBlock.Text | Should -Be 'Saved: 252 WPAD.'
                Invoke-Click $Ui.treeOptionsMenuItem
                $Option = $Ui.Dhcp.EditorWindow.Tag.Ui
                $Option.optionVendorComboBox.SelectedIndex = @($Option.optionVendorComboBox.ItemsSource).IndexOf('Microsoft Windows 2000 Options')
                @($Option.optionComboBox.ItemsSource)[0] | Should -Be '001 Microsoft Disable Netbios Option'
                $Option.optionComboBox.SelectedIndex = 0
                $Option.optionValueTextBox.Text = '1'
                Invoke-Click $Option.optionOkButton
                Invoke-Click $Ui.treeOptionsMenuItem
                $Option = $Ui.Dhcp.EditorWindow.Tag.Ui
                $Option.optionUserComboBox.SelectedIndex = @($Option.optionUserComboBox.ItemsSource).IndexOf('IP Phones')
                $Option.optionComboBox.SelectedIndex = @($Option.optionComboBox.ItemsSource).IndexOf('003 Router')
                $Option.optionValueTextBox.Text = '10.0.0.254'
                Invoke-Click $Option.optionOkButton
                @($Ui.dhcpGrid.ItemsSource | ForEach-Object { "$($_.Name) | $($_.Column1) | $($_.Column2) | $($_.Column3)" }) | Should -Be @(
                    '001 Microsoft Disable Netbios Option | Microsoft Windows 2000 Options | 1 | '
                    '003 Router | Standard | 10.0.0.254 | IP Phones'
                    '006 DNS Servers | Standard | 10.0.0.10, 10.0.0.11 | '
                    '015 DNS Domain Name | Standard | corp.contoso.com | '
                    '252 WPAD | Standard | http://wpad.corp.contoso.com/wpad.dat | ')

                # The policies of a scope: New Policy from its folder, its conditions, range and lease.
                $null = & $Ui.SelectPath @{ Kind = 'Policies'; Server = 'dhcp01.corp.contoso.com'; ScopeId = '10.0.1.0' }
                $Ui.nodeTitleTextBlock.Text | Should -Be 'Policies'
                $Ui.rowEmptyTextBlock.Text | Should -Be 'No policy here: New Policy... in the menu.'
                & $Shown 'tree' | Should -Be @('NewPolicy')
                Invoke-Click $Ui.treeNewPolicyMenuItem
                $Window = $Ui.Dhcp.EditorWindow
                $Policy = $Window.Tag.Ui
                @($Window.Title, $Policy.policyRangePanel.IsVisible, $Policy.policyEnabledCheckBox.IsChecked, $Policy.policyLeasePanel.IsEnabled) | Should -Be @('New Policy', $true, $true, $false)
                $Policy.policyHintTextBlock.Text | Should -BeLike '*user classes *IP Phones*'
                $Policy.policyUserClassTextBox.Text = 'IP Phones'
                Invoke-Click $Policy.policyOkButton
                $Policy.policyErrorTextBlock.Text | Should -Be 'Not saved: The name of the policy is required.'
                $Policy.policyNameTextBox.Text = 'Phones'
                $Policy.policyRangeTextBox.Text = '10.0.1.220 - 10.0.1.239'
                $Policy.policyLeaseCheckBox.IsChecked = $true
                $Policy.policyLeasePanel.IsEnabled | Should -BeTrue
                $Policy.policyDaysUpDown.Value = 1
                Invoke-Click $Policy.policyOkButton
                $Window.IsVisible | Should -BeFalse
                $Ui.errorBannerTextBlock.Text | Should -Be 'Saved: Phones.'
                @($Ui.dhcpGrid.Columns | Where-Object IsVisible | ForEach-Object Header) | Should -Be @('Policy Name', 'Processing Order', 'Status', 'Conditions', 'Description')
                Invoke-Click $Ui.treeNewPolicyMenuItem
                $Policy = $Ui.Dhcp.EditorWindow.Tag.Ui
                $Policy.policyNameTextBox.Text = 'Hyper-V'
                $Policy.policyMacAddressTextBox.Text = '00:15:5D*'
                Invoke-Click $Policy.policyOkButton
                @($Ui.dhcpGrid.ItemsSource | ForEach-Object { "$($_.Name) | $($_.Column1) | $($_.Column2) | $($_.Column3)" }) | Should -Be @(
                    'Phones | 1 | Enabled | User Class = IP Phones', 'Hyper-V | 2 | Enabled | MAC Address = 00-15-5d*')
                @($Ui.dhcpTreeView.SelectedItem.Children.Header) | Should -Be @('Phones', 'Hyper-V')

                # A policy from its row: moved up, disabled.
                $Ui.dhcpGrid.SelectedItem = @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ 'Hyper-V')[0]
                & $Shown 'row' | Should -Be @('NewPolicy', 'Options', 'DisablePolicy', 'MoveUp', 'Delete', 'Properties')
                Invoke-Click $Ui.rowMoveUpMenuItem
                $Ui.errorBannerTextBlock.Text | Should -Be 'Hyper-V: processing order 1.'
                @($Ui.dhcpGrid.ItemsSource.Name) | Should -Be @('Hyper-V', 'Phones')
                $Ui.dhcpGrid.SelectedItem = @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ 'Hyper-V')[0]
                & $Shown 'row' | Should -Be @('NewPolicy', 'Options', 'DisablePolicy', 'MoveDown', 'Delete', 'Properties')
                Invoke-Click $Ui.rowDisablePolicyMenuItem
                $Ui.errorBannerTextBlock.Text | Should -Be 'Hyper-V: disabled.'
                @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ 'Hyper-V' | ForEach-Object { "$($_.Column2) $($_.Opacity)" }) | Should -Be 'Disabled 0.55'

                # A policy opened: its options, in those of the scope too.
                & $Ui.OpenRow @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ 'Phones')[0]
                $Ui.nodeTitleTextBlock.Text | Should -Be 'Phones'
                $Ui.nodePathTextBlock.Text | Should -Be 'dhcp01.corp.contoso.com - Scope [10.0.1.0] Paris - Workstations - User Class = IP Phones - Lease duration: 1 day(s)'
                & $Shown 'tree' | Should -Be @('Options', 'DisablePolicy', 'MoveUp', 'Delete', 'Properties')
                Invoke-Click $Ui.treeOptionsMenuItem
                $Option = $Ui.Dhcp.EditorWindow.Tag.Ui
                @($Option.optionLevelTextBlock.Text, $Option.optionUserPanel.IsVisible) | Should -Be @('Policy Phones of Scope [10.0.1.0] Paris - Workstations', $false)
                $Option.optionComboBox.SelectedIndex = @($Option.optionComboBox.ItemsSource).IndexOf('066 Boot Server Host Name')
                $Option.optionValueTextBox.Text = 'tftp.corp.contoso.com'
                Invoke-Click $Option.optionOkButton
                @($Ui.dhcpGrid.ItemsSource | ForEach-Object { "$($_.Name) | $($_.Column2) | $($_.Column4)" }) | Should -Be @('066 Boot Server Host Name | tftp.corp.contoso.com | Phones')
                $Ui.dhcpGrid.SelectedItem = @($Ui.dhcpGrid.ItemsSource)[0]
                Invoke-Click $Ui.rowPropertiesMenuItem
                $Option = $Ui.Dhcp.EditorWindow.Tag.Ui
                @($Ui.Dhcp.EditorWindow.Title, $Option.optionValueTextBox.Text) | Should -Be @('066 Boot Server Host Name Properties', 'tftp.corp.contoso.com')
                $Ui.Dhcp.EditorWindow.Close()
                $null = & $Ui.SelectPath @{ Kind = 'ScopeOptions'; Server = 'dhcp01.corp.contoso.com'; ScopeId = '10.0.1.0' }
                @($Ui.dhcpGrid.ItemsSource | ForEach-Object { "$($_.Name) | $($_.Column4)" }) | Should -Be @('003 Router | ', '066 Boot Server Host Name | Phones')

                # Its properties: renamed, its lease that of the scope again; its node shown again.
                $null = & $Ui.SelectPath @{ Kind = 'Policy'; Server = 'dhcp01.corp.contoso.com'; ScopeId = '10.0.1.0'; Policy = 'Phones' }
                Invoke-Click $Ui.treePropertiesMenuItem
                $Window = $Ui.Dhcp.EditorWindow
                $Policy = $Window.Tag.Ui
                $Window.Title | Should -Be 'Phones Properties'
                @($Policy.policyUserClassTextBox.Text, $Policy.policyRangeTextBox.Text, $Policy.policyLeaseCheckBox.IsChecked, $Policy.policyDaysUpDown.Value) | Should -Be @('IP Phones', '10.0.1.220 - 10.0.1.239', $true, 1)
                $Policy.policyNameTextBox.Text = 'VoIP'
                $Policy.policyLeaseCheckBox.IsChecked = $false
                Invoke-Click $Policy.policyOkButton
                $Window.IsVisible | Should -BeFalse
                $Ui.nodeTitleTextBlock.Text | Should -Be 'VoIP'
                $Saved = @($Server.ReadPolicies($Scope) | Where-Object Name -EQ 'VoIP')[0]
                $Saved.LeaseDuration | Should -BeNullOrEmpty
                @($Server.ReadOptions($Scope, '') | Where-Object PolicyName -EQ 'VoIP').OptionId | Should -Be @(66)

                # A policy of the server: no range; its conditions, one of them holding.
                $null = & $Ui.SelectPath @{ Kind = 'Policies'; Server = 'dhcp01.corp.contoso.com' }
                $Ui.nodePathTextBlock.Text | Should -Be 'dhcp01.corp.contoso.com'
                Invoke-Click $Ui.treeNewPolicyMenuItem
                $Policy = $Ui.Dhcp.EditorWindow.Tag.Ui
                $Policy.policyRangePanel.IsVisible | Should -BeFalse
                $Policy.policyNameTextBox.Text = 'Microsoft'
                $Policy.policyConditionComboBox.SelectedIndex = 1
                $Policy.policyVendorClassTextBox.Text = 'Microsoft Windows 2000 Options'
                $Policy.policyFqdnOperatorComboBox.SelectedIndex = 1
                $Policy.policyFqdnTextBox.Text = '*.lab.corp.contoso.com'
                Invoke-Click $Policy.policyOkButton
                @($Ui.dhcpGrid.ItemsSource | ForEach-Object { "$($_.Name) | $($_.Column1) | $($_.Column3)" }) | Should -Be @(
                    'Microsoft | 1 | Vendor Class = Microsoft Windows 2000 Options OR Fully Qualified Domain Name <> *.lab.corp.contoso.com')
                @($Server.ReadPolicies($null)).Name | Should -Be @('Microsoft')

                # A policy deleted from its node, with its options: its folder shown.
                $null = & $Ui.SelectPath @{ Kind = 'Policy'; Server = 'dhcp01.corp.contoso.com'; ScopeId = '10.0.1.0'; Policy = 'VoIP' }
                Invoke-Click $Ui.treeDeleteMenuItem
                $Action = $Ui.Dhcp.ActionWindow.Tag.Ui
                $Action.actionMessageTextBlock.Text | Should -Be 'Do you want to delete the policy VoIP? Its options are deleted with it.'
                Invoke-Click $Action.actionOkButton
                $Ui.errorBannerTextBlock.Text | Should -Be 'Deleted: VoIP.'
                $Ui.nodeTitleTextBlock.Text | Should -Be 'Policies'
                @($Ui.dhcpGrid.ItemsSource.Name) | Should -Be @('Hyper-V')
                @($Server.ReadOptions($Scope, '')).OptionId | Should -Be @(3)

                # The definition of its own deleted with its value.
                $null = & $Ui.SelectPath @{ Kind = 'Definitions'; Server = 'dhcp01.corp.contoso.com' }
                $Ui.dhcpGrid.SelectedItem = @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ '252 WPAD')[0]
                & $Shown 'row' | Should -Be @('NewDefinition', 'Delete', 'Properties')
                Invoke-Click $Ui.rowDeleteMenuItem
                $Action = $Ui.Dhcp.ActionWindow.Tag.Ui
                $Action.actionMessageTextBlock.Text | Should -Be 'Do you want to delete the definition of the option 252 WPAD? Its values are deleted with it.'
                Invoke-Click $Action.actionOkButton
                @($Server.ReadOptions($null, '')).OptionId | Should -Not -Contain 252

                # Kea: its policies and definitions, no classes.
                $null = & $Ui.SelectPath @{ Kind = 'Server'; Server = 'http://kea01.corp.contoso.com:8000/' }
                @($Ui.dhcpGrid.ItemsSource.Name) | Should -Be @('Scope [10.0.3.0] Lyon - Workstations', 'Server Options', 'Policies', 'Option Definitions')
            }
        }

        It 'Authorizes and unauthorizes a DHCP server of Windows; Kea has neither, nor inactive scopes' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCDhcpManagerWindow -Directory $Directory -OnShown {
                param($Ui)
                $Shown = { param($Prefix) $null = & $Ui.UpdateMenu -Prefix $Prefix; @(foreach ($Name in $DhcpActions) { if ($Ui["$Prefix$($Name)MenuItem"].IsVisible) { $Name } }) }
                Invoke-Click $Ui.treeAuthorizeMenuItem
                $Window = $Ui.Dhcp.EditorWindow
                $Window.Title | Should -Be 'Authorize a DHCP Server'
                $Field = $Window.Tag.Ui
                $Field.fieldFirstTextBox.Text = 'dhcp02.corp.contoso.com'
                $Field.fieldSecondTextBox.Text = '10.0.0.13'
                Invoke-Click $Field.fieldOkButton
                $Window.IsVisible | Should -BeFalse
                $Ui.errorBannerTextBlock.Text | Should -Be 'Authorized: dhcp02.corp.contoso.com (10.0.0.13).'
                @(Get-OADUCDhcpAuthorizedServer -Directory $Directory | ForEach-Object { "$_" }) | Should -Be @('dhcp01.corp.contoso.com (10.0.0.12)', 'dhcp02.corp.contoso.com (10.0.0.13)')

                $null = & $Ui.SelectPath @{ Kind = 'Server'; Server = 'dhcp01.corp.contoso.com' }
                Invoke-Click $Ui.treeUnauthorizeMenuItem
                $Action = $Ui.Dhcp.ActionWindow.Tag.Ui
                $Action.actionMessageTextBlock.Text | Should -Be 'Do you want to take the authorization of dhcp01.corp.contoso.com (10.0.0.12) out of corp.contoso.com? A DHCP server of Windows not authorized gives no address anymore.'
                Invoke-Click $Action.actionOkButton
                $Ui.errorBannerTextBlock.Text | Should -Be 'Unauthorized: dhcp01.corp.contoso.com.'
                @(Get-OADUCDhcpAuthorizedServer -Directory $Directory | ForEach-Object { "$_" }) | Should -Be @('dhcp02.corp.contoso.com (10.0.0.13)')
                $null = & $Ui.SelectPath @{ Kind = 'Server'; Server = 'dhcp01.corp.contoso.com' }
                Invoke-Click $Ui.treeUnauthorizeMenuItem
                $Ui.Dhcp.ActionWindow | Should -BeNullOrEmpty
                $Ui.errorBannerTextBlock.Text | Should -Be 'The DHCP server dhcp01.corp.contoso.com is not authorized in corp.contoso.com.'

                # Kea: no authorization in the domain, no inactive scope, no types of clients.
                $null = & $Ui.SelectPath @{ Kind = 'Server'; Server = 'http://kea01.corp.contoso.com:8000/' }
                & $Shown 'tree' | Should -Be @('NewScope')
                $null = & $Ui.SelectPath @{ Kind = 'Scope'; Server = 'http://kea01.corp.contoso.com:8000/'; ScopeId = '10.0.3.0' }
                & $Shown 'tree' | Should -Be @('NewReservation', 'Delete', 'Properties')
                Invoke-Click $Ui.treePropertiesMenuItem
                $Ui.Dhcp.EditorWindow.Tag.Ui.scopeActiveCheckBox.IsVisible | Should -BeFalse
                $Ui.Dhcp.EditorWindow.Close()
                Invoke-Click $Ui.treeNewReservationMenuItem
                $Ui.Dhcp.EditorWindow.Tag.Ui.reservationTypePanel.IsVisible | Should -BeFalse
                $Ui.Dhcp.EditorWindow.Close()
            }
        }

        It 'Reads an ISC dhcpd from its dhcpd.conf, its scopes not changed; the key of OMAPI given for the session' {
            $Configuration = Join-Path $TestDrive 'dhcpd.conf'
            [System.IO.File]::WriteAllText($Configuration, "# Workstations`nsubnet 192.168.252.0 netmask 255.255.255.0 {`n    range 192.168.252.100 192.168.252.149;`n}`n")
            $Isc = Get-OADUCDhcpServer -OmapiHost 127.0.0.1 -ConfigurationPath $Configuration
            try {
                Start-OADUCDhcpManagerWindow -DhcpServer $Isc -OnShown {
                    param($Ui)
                    $Shown = { param($Prefix) $null = & $Ui.UpdateMenu -Prefix $Prefix; @(foreach ($Name in $DhcpActions) { if ($Ui["$Prefix$($Name)MenuItem"].IsVisible) { $Name } }) }
                    & $Shown 'tree' | Should -BeNullOrEmpty -Because 'no domain to authorize a server in'
                    $null = & $Ui.SelectPath @{ Kind = 'Server'; Server = '127.0.0.1' }
                    @($Ui.dhcpGrid.ItemsSource.Name) | Should -Be @('Scope [192.168.252.0] Workstations', 'Server Options', 'Policies', 'Option Definitions')
                    & $Shown 'tree' | Should -Be @('Credential') -Because 'dhcpd.conf is not written'
                    $null = & $Ui.SelectPath @{ Kind = 'Scope'; Server = '127.0.0.1'; ScopeId = '192.168.252.0' }
                    & $Shown 'tree' | Should -Be @('NewReservation', 'Properties')
                    Invoke-Click $Ui.treePropertiesMenuItem
                    $Scope = $Ui.Dhcp.EditorWindow.Tag.Ui
                    @($Scope.scopeOkButton.IsEnabled, $Scope.scopeErrorTextBlock.Text) | Should -Be @($false, "The scopes of 127.0.0.1 are read here, not changed (ISC dhcpd 127.0.0.1 (OMAPI, dhcpd.conf)).")
                    $Ui.Dhcp.EditorWindow.Close()

                    $null = & $Ui.SelectPath @{ Kind = 'Server'; Server = '127.0.0.1' }
                    Invoke-Click $Ui.treeCredentialMenuItem
                    $Window = $Ui.Dhcp.EditorWindow
                    $Window.Title | Should -Be 'Credentials'
                    $Field = $Window.Tag.Ui
                    @($Field.fieldFirstTextBlock.Text, $Field.fieldFirstTextBox.Text, $Field.fieldSecondTextBlock.Text, [int]$Field.fieldSecondTextBox.PasswordChar) | Should -Be @('Key name:', 'omapi_key', 'Secret:', 0x25CF)
                    $Field.fieldSecondTextBox.Text = 'c2VjcmV0LW9mLW9hZHVjLXRlc3Rz'
                    Invoke-Click $Field.fieldOkButton
                    $Window.IsVisible | Should -BeFalse
                    $Ui.errorBannerTextBlock.Text | Should -Be 'The credentials of 127.0.0.1 are kept for this session.'
                }
                $Isc.OmapiKey.UserName | Should -Be 'omapi_key'
                $Isc.OmapiKey.GetNetworkCredential().Password | Should -Be 'c2VjcmV0LW9mLW9hZHVjLXRlc3Rz'
            } finally { $script:OADUCDhcpCredential.Remove('127.0.0.1') }
        }

        It 'Speaks French, and says when the domain has no DHCP server' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            try {
                Start-OADUCDhcpManagerWindow -Directory $Directory -Language 'fr-FR' -OnShown {
                    param($Ui)
                    $null = & $Ui.SelectPath @{ Kind = 'Scope'; Server = 'dhcp01.corp.contoso.com'; ScopeId = '10.0.1.0' }
                    $Ui.nodeTitleTextBlock.Text | Should -Be "`u{C9}tendue [10.0.1.0] Paris - Workstations"
                    @($Ui.dhcpGrid.ItemsSource.Name) | Should -Be @("Pool d'adresses", 'Baux d''adresses', "R`u{E9}servations", "Options d'`u{E9}tendue", "Strat`u{E9}gies")
                    $null = & $Ui.SelectPath @{ Kind = 'Leases'; Server = 'dhcp01.corp.contoso.com'; ScopeId = '10.0.1.0' }
                    @($Ui.dhcpGrid.Columns | Where-Object IsVisible | ForEach-Object Header) | Should -Be @("Adresse IP du client", 'Nom', "Expiration du bail", 'ID unique')
                    @($Ui.rowAddReservationMenuItem.Header, $Ui.treeNewScopeMenuItem.Header, $Ui.treeNewPolicyMenuItem.Header, $Ui.treeMoveUpMenuItem.Header) | Should -Be @("Ajouter `u{E0} la r`u{E9}servation", "Nouvelle `u{E9}tendue...", "Nouvelle strat`u{E9}gie...", 'Monter')
                    $Ui.dhcpGrid.SelectedItem = @($Ui.dhcpGrid.ItemsSource | Where-Object Name -EQ '10.0.1.101')[0]
                    Invoke-Click $Ui.rowAddReservationMenuItem
                    @($Ui.Dhcp.EditorWindow.Title, $Ui.Dhcp.EditorWindow.Tag.Ui.reservationOkButton.Content) | Should -Be @("Nouvelle r`u{E9}servation", 'OK')
                    $Ui.Dhcp.EditorWindow.Close()
                }
            } finally { $null = Set-OADUCLanguage -Language 'en-US' }
            $Empty = Import-OADUCDirectory -Path (Join-Path $PSScriptRoot 'OADUC.PasswordPolicy.sample.json')
            Start-OADUCDhcpManagerWindow -Directory $Empty -OnShown {
                param($Ui)
                @(@($Ui.dhcpTreeView.ItemsSource)[0].Children) | Should -BeNullOrEmpty
                $Ui.rowEmptyTextBlock.IsVisible | Should -BeTrue
            }
        }
    }

    Describe 'Configuration window' -Skip:$AvaloniaMissing {
        AfterEach { Use-OADUCDomainConfiguration -Directory $null }

        It 'Lists the settings of the domain, changes each one as its kind is, checked, and saves them, the roles kept' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            New-OADUCDelegationRole -Directory $Directory -Predefined -Confirm:$false
            Start-OADUCConfigurationConsole -Directory $Directory -OnShown {
                param($Ui)
                $Ui.Window.Title | Should -Be 'Configuration of the domain'
                $Ui.pathTextBlock.Text | Should -BeLike 'For every console of the domain: SYSVOL\corp.contoso.com\OADUC\Configuration.psd1 (*).'
                @($Ui.saveButton.IsEnabled, $Ui.noSettingTextBlock.IsVisible, $Ui.settingPanel.IsVisible) | Should -Be @($true, $true, $false)
                $Rows = @($Ui.settingsList.ItemsSource)
                @($Rows.Key) | Should -Not -Contain 'Delegation.Roles' -Because 'the console Delegation defines the roles'
                @($Rows.Key) | Should -Contain 'View.HideUnmanagedFor'
                $Row = $Rows | Where-Object Key -EQ 'Audit.Enabled'
                "$($Row.Value) | $($Row.Default) | $($Row.Source)" | Should -Be 'Value: Yes | Default: Yes | Default'

                $Ui.settingsList.SelectedItem = $Row
                @($Ui.valueCheckBox.IsVisible, $Ui.valueComboBox.IsVisible, $Ui.valueTextBox.IsVisible, $Ui.groupsButton.IsVisible, $Ui.removeButton.IsEnabled) | Should -Be @($true, $false, $false, $false, $false)
                $Ui.settingDescriptionTextBlock.Text | Should -Be 'Whether the changes are written to the audit log: yes by default.'
                $Ui.valueCheckBox.IsChecked = $false
                Invoke-Click $Ui.setButton
                $Ui.statusTextBlock.Text | Should -Be 'Audit.Enabled = No: not saved yet.'
                $Row = @($Ui.settingsList.ItemsSource) | Where-Object Key -EQ 'Audit.Enabled'
                "$($Row.Value) | $($Row.Source)" | Should -Be 'Value: No | Set for the domain'
                $Ui.removeButton.IsEnabled | Should -BeTrue

                $Ui.settingsList.SelectedItem = @($Ui.settingsList.ItemsSource) | Where-Object Key -EQ 'Password.Kind'
                $Ui.valueComboBox.IsVisible | Should -BeTrue
                @($Ui.valueComboBox.ItemsSource) | Should -Be @('Password', 'Passphrase')
                $Ui.valueComboBox.SelectedItem = 'Passphrase'
                Invoke-Click $Ui.setButton

                $Ui.settingsList.SelectedItem = @($Ui.settingsList.ItemsSource) | Where-Object Key -EQ 'Log.RetentionDays'
                $Ui.valueTextBox.Text = '-3'
                Invoke-Click $Ui.setButton
                $Ui.statusTextBlock.Text | Should -Be 'Log.RetentionDays must be a number of 0 or more.'
                $Ui.Config.Values.ContainsKey('Log.RetentionDays') | Should -BeFalse -Because 'a wrong value is not kept'
                $Ui.valueTextBox.Text = ' 45 '
                Invoke-Click $Ui.setButton
                $Ui.Config.Values['Log.RetentionDays'] | Should -BeOfType [int]

                $Ui.settingsList.SelectedItem = @($Ui.settingsList.ItemsSource) | Where-Object Key -EQ 'View.HideUnmanagedFor'
                $Ui.groupsButton.IsVisible | Should -BeTrue
                $Ui.valueTextBox.Text = 'GG-Tier1-Admins'
                Invoke-Click $Ui.groupsButton
                $Select = $Ui.Config.SelectWindow.Tag
                $Select.Ui.selectSearchTextBox.Text = 'GG-Paris'
                Invoke-OADUCSelectObjectFind -State $Select
                $Select.Ui.selectGrid.SelectedItems.Add(@($Select.Ui.selectGrid.ItemsSource)[0])
                Invoke-Click $Select.Ui.selectOkButton
                $Ui.valueTextBox.Text | Should -Be 'GG-Tier1-Admins, GG-Paris-Helpdesk'
                $Ui.statusTextBlock.Text | Should -Be 'Set the value to keep the groups of View.HideUnmanagedFor.'
                Invoke-Click $Ui.setButton

                $Ui.settingsList.SelectedItem = @($Ui.settingsList.ItemsSource) | Where-Object Key -EQ 'Log.RetentionDays'
                Invoke-Click $Ui.removeButton
                $Ui.statusTextBlock.Text | Should -Be 'Log.RetentionDays taken out of the configuration of the domain: its default applies. Not saved yet.'
                $Ui.Config.Dirty | Should -BeTrue
                Invoke-Click $Ui.saveButton
                $Ui.statusTextBlock.Text | Should -BeLike 'Saved: SYSVOL\corp.contoso.com\OADUC\Configuration.psd1*'
                $Ui.Config.Dirty | Should -BeFalse
                $Ui.settingKeyTextBlock.Text | Should -Be 'Log.RetentionDays' -Because 'the setting stays selected'
            }
            $Saved = ConvertFrom-OADUCConfigurationByte -Bytes $Directory.ReadConfigurationFile()
            "$($Saved.Audit.Enabled) $($Saved.Password.Kind) $($Saved.View.HideUnmanagedFor) $($Saved.Log.Count)" | Should -Be 'False Passphrase GG-Tier1-Admins, GG-Paris-Helpdesk 0'
            @(Get-OADUCDelegationRole -Directory $Directory).Count | Should -Be 9 -Because 'the roles are kept as they are'
        }

        It 'Asks once more before closing with changes not saved' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Start-OADUCConfigurationConsole -Directory $Directory -OnShown {
                param($Ui)
                $Ui.Window.Close()
                $Ui.Window.IsVisible | Should -BeFalse -Because 'nothing changed'
            }
            Start-OADUCConfigurationConsole -Directory $Directory -OnShown {
                param($Ui)
                $Ui.settingsList.SelectedItem = @($Ui.settingsList.ItemsSource) | Where-Object Key -EQ 'Log.SystemLog'
                $Ui.valueCheckBox.IsChecked = $false
                Invoke-Click $Ui.setButton
                $Ui.Window.Close()
                $Ui.Window.IsVisible | Should -BeTrue
                $Ui.statusTextBlock.Text | Should -Be 'Your changes are not saved: Save them, or close again to drop them.'
                $Ui.Window.Close()
                $Ui.Window.IsVisible | Should -BeFalse
            }
            $Directory.ReadConfigurationFile() | Should -BeNullOrEmpty -Because 'closing drops the changes'
        }

        It 'Shows the configuration without changing it to <Case>' -ForEach @(
            @{ Case = 'an account that is not an administrator of the domain'; ReadOnly = $false; Message = 'Only the administrators of the domain change it: the configuration is shown, not saved.' }
            @{ Case = 'a directory read only'; ReadOnly = $true; Message = 'This directory cannot be written: the configuration is shown, not saved.' }
        ) {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Directory.IsDomainAdministrator = $ReadOnly
            $Directory.IsReadOnly = $ReadOnly
            Start-OADUCConfigurationConsole -Directory $Directory -OnShown {
                param($Ui)
                $Ui.pathTextBlock.Text | Should -BeLike "* $Message"
                $Ui.saveButton.IsEnabled | Should -BeFalse
                $Ui.settingsList.SelectedItem = @($Ui.settingsList.ItemsSource) | Where-Object Key -EQ 'Password.Length'
                @($Ui.valueTextBox.IsEnabled, $Ui.setButton.IsEnabled, $Ui.removeButton.IsEnabled) | Should -Be @($false, $false, $false)
                & $Ui.SetValue
                $Ui.Config.Dirty | Should -BeFalse
            }
        }

        It 'Says why without a domain, and shows the defaults' {
            Start-OADUCConfigurationConsole -Directory $null -DirectoryError 'The server is not operational.' -OnShown {
                param($Ui)
                @($Ui.errorBanner.IsVisible, $Ui.saveButton.IsEnabled) | Should -Be @($true, $false)
                $Ui.errorBannerTextBlock.Text | Should -Be 'The domain could not be read: The server is not operational.'
                @($Ui.settingsList.ItemsSource | Where-Object { $_.Setting.IsSet }) | Should -BeNullOrEmpty
                @($Ui.settingsList.ItemsSource).Count | Should -BeGreaterThan 15
            }
        }

        It 'Speaks French: the window, the descriptions of the settings, the values' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            try {
                Start-OADUCConfigurationConsole -Directory $Directory -Language 'fr-FR' -OnShown {
                    param($Ui)
                    $Ui.Window.Title | Should -Be 'Configuration du domaine'
                    $Row = @($Ui.settingsList.ItemsSource) | Where-Object Key -EQ 'View.ShowUnmanaged'
                    "$($Row.Value) | $($Row.Source)" | Should -Be "Valeur : Oui | Par d`u{E9}faut"
                    $Ui.settingsList.SelectedItem = @($Ui.settingsList.ItemsSource) | Where-Object Key -EQ 'View.HideUnmanagedFor'
                    $Ui.settingDescriptionTextBlock.Text | Should -BeLike "Groupes dont les membres ne voient que ce qu'ils g`u{E8}rent, *"
                    @($Ui.groupsButton.Content.Children[1].Text, $Ui.setButton.Content.Children[1].Text, $Ui.saveButton.Content.Children[1].Text) | Should -Be @('Ajouter des groupes...', "D`u{E9}finir la valeur", 'Enregistrer')
                }
            } finally { $null = Set-OADUCLanguage -Language 'en-US' }
        }
    }

    Describe 'Audit log window' -Skip:$AvaloniaMissing {
        BeforeAll {
            # A log of two domains: changes of now, of ten days ago and of a year ago, and a line
            # of HGPM, which shares the folder and which the window leaves out.
            $Log = Join-Path $TestDrive 'AuditLog'
            $null = New-Item -ItemType Directory -Path $Log -Force
            function New-TestEntry {
                param([datetime]$Time, [string]$Domain, [string]$Account, [string]$Action, [string]$Target, [string]$ObjectClass, [string]$ObjectName, [hashtable]$Details = @{})
                [ordered]@{
                    Format = 'OADUC.Audit/1'; Time = $Time.ToUniversalTime().ToString('o'); Domain = $Domain; Server = "dc1.$Domain"
                    Account = $Account; Computer = 'ADMIN-PC'; Action = $Action; Target = $Target
                    ObjectClass = if ($ObjectClass) { $ObjectClass }; ObjectName = if ($ObjectName) { $ObjectName }; Details = $Details
                } | ConvertTo-Json -Compress -Depth 5
            }
            $Now = [datetime]::UtcNow
            $Alice = 'CN=Alice Martin,OU=Users,DC=contoso,DC=com'
            Set-Content -LiteralPath (Join-Path $Log 'contoso.com-2026-10.jsonl') -Encoding utf8 -Value @(
                (New-TestEntry -Time $Now.AddDays(-10) -Domain 'contoso.com' -Account 'CONTOSO\admin1' -Action 'NewUser' -Target $Alice -ObjectClass 'user' -ObjectName 'Alice Martin')
                (New-TestEntry -Time $Now.AddMinutes(-5) -Domain 'contoso.com' -Account 'CONTOSO\tiers1' -Action 'SetUser' -Target $Alice -ObjectClass 'user' -ObjectName 'Alice Martin' -Details @{ Attribute = 'telephoneNumber'; Value = '+33 1 23 45 67 89' })
                (New-TestEntry -Time $Now.AddDays(-400) -Domain 'contoso.com' -Account 'CONTOSO\admin1' -Action 'SaveConfiguration' -Target 'Configuration')
                ('{"Format":"PSGPOTools.Audit/1","Time":"' + $Now.AddMinutes(-1).ToString('o') + '","Domain":"contoso.com","Account":"CONTOSO\\admin1","Action":"NewGpo","Target":"CN=Policies","GpoName":"C - Servers"}')
            )
            Set-Content -LiteralPath (Join-Path $Log 'fabrikam.com-2026-10.jsonl') -Encoding utf8 -Value @(
                (New-TestEntry -Time $Now.AddHours(-2) -Domain 'fabrikam.com' -Account 'FABRIKAM\admin' -Action 'NewOrganizationalUnit' -Target 'OU=Servers,DC=fabrikam,DC=com' -ObjectClass 'organizationalUnit' -ObjectName 'Servers')
            )
        }

        It 'Shows the changes, newest first, filtered by period, domain, action and a search, their details, and exports them' {
            Start-OADUCAuditLogWindow -Path $Log -OnShown {
                param($Ui)
                $Ui.Window.Title | Should -Be 'Audit Log'
                $Ui.Window.Icon | Should -Not -BeNullOrEmpty
                $Ui.logoImage.Source.PixelSize.Width | Should -Be 256
                @($Ui.auditGrid.Columns | ForEach-Object Header) | Should -Be @('Time', 'Account', 'Action', 'Object', 'Type', 'Tier', 'Check', 'Computer', 'Domain')
                $Ui.Window.UpdateLayout()
                # What the other columns leave, at least its minimum: the window is no larger than the
                # screen (1024 x 768 on a Windows runner of the CI), its border and scroll bar aside.
                $Others = (@($Ui.auditGrid.Columns | Where-Object { $_ -ne $Ui.auditGrid.Columns[3] }) | Measure-Object -Property ActualWidth -Sum).Sum
                $Ui.auditGrid.Columns[3].ActualWidth | Should -BeGreaterOrEqual ([Math]::Max(120, $Ui.auditGrid.Bounds.Width - $Others - 40)) -Because 'the object takes what the other columns leave'
                $Ui.auditFolderTextBox.Text | Should -Be $Log
                $Ui.auditPeriodComboBox.SelectedIndex | Should -Be 2 -Because 'the last 30 days at first'
                @($Ui.auditGrid.ItemsSource).Count | Should -Be 3
                @($Ui.auditGrid.ItemsSource)[0].Action | Should -Be 'SetUser' -Because 'the newest first; an action without a text by its name'
                @($Ui.auditGrid.ItemsSource)[0].Object | Should -Be 'Alice Martin'
                @($Ui.auditGrid.ItemsSource)[0].ObjectClass | Should -Be 'User'
                @($Ui.auditGrid.ItemsSource)[1].ObjectClass | Should -Be 'Organizational unit'
                $Ui.auditSummaryTextBlock.Text | Should -Be '3 change(s) shown, 4 in the log' -Because 'the line of HGPM is not one of OADUC'
                $Ui.auditStatusTextBlock.Text | Should -BeNullOrEmpty -Because 'the line of HGPM is left out without a word'
                @($Ui.auditDomainComboBox.ItemsSource) | Should -Be @('All the domains', 'contoso.com', 'fabrikam.com')
                @($Ui.auditActionComboBox.ItemsSource) | Should -Be @('All the actions', 'Configuration saved', 'Organizational unit created', 'SetUser', 'User created') -Because 'by their text; an action without a text by its name'

                $Ui.auditPeriodComboBox.SelectedIndex = 3
                @($Ui.auditGrid.ItemsSource).Count | Should -Be 4
                @($Ui.auditGrid.ItemsSource)[3].Object | Should -Be 'Configuration' -Because 'the target, without an object'
                $Ui.auditPeriodComboBox.SelectedIndex = 0
                @($Ui.auditGrid.ItemsSource).Count | Should -Be 2
                $Ui.auditPeriodComboBox.SelectedIndex = 3
                $Ui.auditDomainComboBox.SelectedIndex = 2
                @($Ui.auditGrid.ItemsSource).Account | Should -Be @('FABRIKAM\admin')
                $Ui.auditDomainComboBox.SelectedIndex = 0
                $Ui.auditActionComboBox.SelectedIndex = 4
                @($Ui.auditGrid.ItemsSource).Account | Should -Be @('CONTOSO\admin1')
                $Ui.auditActionComboBox.SelectedIndex = 0
                $Ui.auditSearchTextBox.Text = 'unit'
                @($Ui.auditGrid.ItemsSource).Object | Should -Be @('Servers') -Because 'the search reads the type of the object'
                $Ui.auditSearchTextBox.Text = 'telephonenumber tiers1'
                @($Ui.auditGrid.ItemsSource).Count | Should -Be 1 -Because 'the search reads the details too, every word'

                # The rows laid out before one is selected.
                Invoke-UiLoop -TimeoutMilliseconds 300
                $Ui.auditGrid.SelectedIndex = 0
                $Ui.auditDetailsBorder.IsVisible | Should -BeTrue
                $Ui.auditDetailsTitleTextBlock.Text | Should -Be 'SetUser - Alice Martin'
                $Ui.auditDetailsWhoTextBlock.Text | Should -BeLike '* by CONTOSO\tiers1 from ADMIN-PC, on dc1.contoso.com (contoso.com)'
                $Ui.auditDetailsTargetTextBlock.Text | Should -BeLike "Object: Alice Martin (User)*Target: $Alice*Action: SetUser*Check: Not chained. Its line is not chained (Seq, PrevHash): it is not checked."
                $Ui.auditDetailsTextBlock.Text | Should -Be "Attribute: telephoneNumber$([Environment]::NewLine)Value: +33 1 23 45 67 89"

                $Csv = Join-Path $TestDrive 'shown.csv'
                & $Ui.Export -File $Csv
                $Exported = @(Import-Csv -LiteralPath $Csv)
                $Exported.Action | Should -Be @('SetUser')
                $Exported.ObjectClass | Should -Be @('user')
                $Exported.ObjectName | Should -Be @('Alice Martin')
                $Ui.auditStatusTextBlock.Text | Should -Be "1 change(s) exported to $Csv."

                $Ui.auditSearchTextBox.Text = 'nothing like this'
                $Ui.auditGrid.IsVisible | Should -BeFalse
                $Ui.auditEmptyTextBlock.Text | Should -Be 'No change matches the filters.'
                $Ui.auditExportButton.IsEnabled | Should -BeFalse
            }
        }

        It 'Says when the folder holds no log yet, and speaks French' {
            try {
                Start-OADUCAuditLogWindow -Path (Join-Path $TestDrive 'none') -Language 'fr-FR' -OnShown {
                    param($Ui)
                    $Ui.Window.Title | Should -Be "Journal d'audit"
                    @($Ui.auditGrid.Columns | ForEach-Object Header)[3..4] | Should -Be @('Objet', 'Type')
                    $Ui.auditStatusTextBlock.Text | Should -BeLike "Pas de journal d'audit dans *"
                    $Ui.auditEmptyTextBlock.Text | Should -Be "Aucune modification dans ce journal d'audit pour l'instant."
                }
            } finally { $null = Set-OADUCLanguage -Language 'en-US' }
        }

        It 'Reads the folder of the configuration of the domain it is given' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Mock Get-OADUCAuditPath { $Log }
            Start-OADUCAuditLogWindow -Directory $Directory -OnShown {
                param($Ui)
                $Ui.auditFolderTextBox.Text | Should -Be $Log
                $Ui.subtitleTextBlock.Text | Should -BeLike "What the consoles and the commands changed in the domain - $($Directory.DomainName) - Connected as *" -Because 'who reads the log'
                @($Ui.auditGrid.ItemsSource).Count | Should -Be 3
            }
        }

        It 'Reads the log of the account without a domain' {
            Mock Get-OADUCPlatform { [OADUCPlatform]@{ ComputerName = 'pc'; OperatingSystem = 'Windows' } }
            Mock Get-OADUCAuditPath { $Log }
            Start-OADUCAuditLogWindow -OnShown {
                param($Ui)
                Invoke-UiLoop -Until { $Ui.auditFolderTextBox.Text }
                $Ui.subtitleTextBlock.Text | Should -Be 'No domain: the audit log of your account.'
                $Ui.auditFolderTextBox.Text | Should -Be $Log
                @($Ui.auditGrid.ItemsSource).Count | Should -Be 3
            }
        }

        It 'Opens from Show-OADUCAuditLog, its folder resolved' {
            Mock Start-OADUCAuditLogWindow { }
            Push-Location $TestDrive
            try { Show-OADUCAuditLog -Path 'AuditLog' -Language 'fr-FR' } finally { Pop-Location; $null = Set-OADUCLanguage -Language 'en-US' }
            Should -Invoke Start-OADUCAuditLogWindow -Times 1 -Exactly -ParameterFilter { $Path -eq $Log -and $Language -eq 'fr-FR' }
        }
    }

    Describe 'Errors of the windows' -Skip:$AvaloniaMissing {
        BeforeAll {
            # A window whose button fails, as a handler of a console with a bug.
            function New-TestFailingWindow {
                param([hashtable]$State, [int]$Clicks = 2)
                Initialize-OADUCAvaloniaRuntime
                $Window = [Avalonia.Markup.Xaml.AvaloniaRuntimeXamlLoader]::Parse("<Window xmlns='https://github.com/avaloniaui' Width='360' Height='220' Title='Window of the test'><Button Name='failButton' Content='Fail'/></Window>")
                $Button = Get-OADUCAvaloniaControl $Window 'failButton'
                # Closures: they run in the loop, once this function has returned.
                $Button.Add_Click({ $State.Clicks++; throw 'The handler of the test failed' }.GetNewClosure())
                $Window.Show()
                # Clicks, each its own action: the error of the first one ends its action.
                $Click = [System.Action] { $Button.RaiseEvent([Avalonia.Interactivity.RoutedEventArgs]::new([Avalonia.Controls.Button]::ClickEvent)) }.GetNewClosure()
                foreach ($Index in 1..$Clicks) { [Avalonia.Threading.Dispatcher]::UIThread.Post($Click) }
                $Window
            }
        }
        BeforeEach { $null = Set-OADUCLanguage -Language 'en-US' }

        It 'Keeps the window open on an error no handler caught: it says it once, and the technical log has it' {
            $State = @{ Clicks = 0; OpenAfter = $null; Shown = $null }
            $Window = New-TestFailingWindow -State $State
            $Timer = [Avalonia.Threading.DispatcherTimer]::new()
            $Timer.Interval = [TimeSpan]::FromMilliseconds(600)
            $Timer.Add_Tick({
                    $Timer.Stop()
                    $State.OpenAfter = $Window.IsVisible
                    $State.Shown = [bool]$script:OADUCWindowLoops[$script:OADUCWindowLoops.Count - 1].Notifications
                    $Window.Close()
                })
            $Timer.Start()
            Invoke-OADUCWindowLoop -Window $Window -KeepOpenOnError
            $State.Clicks | Should -Be 2
            $State.OpenAfter | Should -BeTrue -Because 'the error is handled, the window goes on'
            $State.Shown | Should -BeTrue -Because 'a notification of the window says it'
            $Logged = @(Get-ChildItem -LiteralPath (Get-OADUCLogPath) -File -Filter 'oaduc-*.log' | Select-String -SimpleMatch 'An error was not handled: The handler of the test failed')
            $Logged.Count | Should -Be 1 -Because 'the same error twice in a row is said once'
            $Logged[0].Line | Should -Match '\bERROR\b.*Window of the test'
        }

        It 'Stops the loop and closes the window on such an error without -KeepOpenOnError (the GUI tests)' {
            $State = @{ Clicks = 0 }
            # One click: a second one would wait in the dispatcher for the next window.
            $Window = New-TestFailingWindow -State $State -Clicks 1
            { Invoke-OADUCWindowLoop -Window $Window } | Should -Throw '*The handler of the test failed*'
            $Window.IsVisible | Should -BeFalse
        }
    }

    Describe 'Operations in the background' -Skip:$AvaloniaMissing {
        BeforeAll {
            # One worker for these tests: OADUC imported in its runspace once (some seconds on Windows).
            $Worker = New-OADUCWindowWorker
            # A window that runs $Start once shown, until a callback closes it (or a minute).
            function Invoke-TestOperationWindow {
                param([hashtable]$State, [scriptblock]$Start)
                Initialize-OADUCAvaloniaRuntime
                $Window = [Avalonia.Markup.Xaml.AvaloniaRuntimeXamlLoader]::Parse("<Window xmlns='https://github.com/avaloniaui' Width='320' Height='160' Title='Operation of the test'/>")
                $State.Window = $Window
                $State.Ticks = 0
                # The window answers while the operation runs: its timer ticks.
                $Ticker = [Avalonia.Threading.DispatcherTimer]::new()
                $Ticker.Interval = [TimeSpan]::FromMilliseconds(50)
                $Ticker.Add_Tick({ $State.Ticks++; if ($State.Ticks -gt 1200) { $State.TimedOut = $true; $Window.Close() } }.GetNewClosure())
                $Ticker.Start()
                $Window.Show()
                & $Start
                Invoke-OADUCWindowLoop -Window $Window
                $Ticker.Stop()
                if ($State.TimedOut) { throw 'The operation did not end within a minute.' }
            }
        }
        # An operation a failed test left: not the next test's.
        BeforeEach {
            if ($Worker.Operation) {
                if ($Worker.Operation.Timer) { $Worker.Operation.Timer.Stop() }
                $Worker.PowerShell.Stop()
                $Worker.Operation = $null
            }
        }
        AfterAll { Remove-OADUCWindowWorker -Worker $Worker }

        It 'Runs an operation in the worker, the window answering, and gives back what it returns with the state of the window' {
            $State = @{ Result = $null; Failed = $null; Ticks = 0; Window = $null }
            $Saved = Get-OADUCConfigurationState
            $AddOnsBefore = $script:OADUCAddOn
            try {
                $Marked = $Saved.Clone()
                $Marked.Problem = 'Configuration of the window'
                Set-OADUCConfigurationState -State $Marked
                # An add-on of the window, another of the worker: a change made in the worker asks
                # the add-ons of the worker.
                $script:OADUCAddOn = @{ Searched = $true; Found = @(); Loaded = $true; Items = [System.Collections.Generic.List[object]]::new(); Logo = @{} }
                Add-OADUCAddOnItem -Name 'OADUC.TestWindow' -Version '1.0' -Contract 1 -State Loaded -BeforeChange { throw 'Refused by the add-on of the window.' }
                Invoke-TestOperationWindow -State $State -Start {
                    Start-OADUCWindowOperation -Worker $Worker -Language 'fr-FR' -ArgumentList 'test.labo' -ScriptBlock {
                        param($Name)
                        Start-Sleep -Milliseconds 1500
                        [OADUCDirectory]::new($Name)
                        $script:OADUCLanguage
                        (Get-OADUCConfigurationState).Problem
                        [System.Threading.Thread]::CurrentThread.ManagedThreadId
                        # A method of a class that calls the module (Invoke-OADUCAddOnBeforeChange):
                        # it runs in the runspace that calls it, its own import of OADUC.
                        $script:OADUCAddOn = @{ Searched = $true; Found = @(); Loaded = $true; Items = [System.Collections.Generic.List[object]]::new(); Logo = @{} }
                        Add-OADUCAddOnItem -Name 'OADUC.TestWorker' -Version '1.0' -Contract 1 -State Loaded -BeforeChange { throw 'Refused by the add-on of the worker.' }
                        $Domain = [OADUCLdapDirectory]::new($Name, 'DC=test,DC=labo', "dc1.$Name", 'Samba AD')
                        try { $Domain.AssertWritable(); 'not refused' } catch { $_.Exception.GetBaseException().Message }
                    } -Done { param($Result) $State.Result = $Result; $State.Window.Close() } -Failed { param($ErrorRecord) $State.Failed = $ErrorRecord; $State.Window.Close() }
                }
            } finally {
                Set-OADUCConfigurationState -State $Saved
                $script:OADUCAddOn = $AddOnsBefore
            }
            $State.Failed | Should -BeNullOrEmpty
            $State.Result.Count | Should -Be 5
            $State.Result[0] | Should -BeOfType ([OADUCDirectory]) -Because 'the classes of OADUC are the same types in the worker'
            $State.Result[0].DomainName | Should -Be 'test.labo'
            $State.Result[1] | Should -Be 'fr-FR' -Because 'the language of the window'
            $State.Result[2] | Should -Be 'Configuration of the window' -Because 'the configuration of the domain of the window'
            $State.Result[3] | Should -Not -Be ([System.Threading.Thread]::CurrentThread.ManagedThreadId) -Because 'another thread runs it'
            $State.Result[4] | Should -Be 'Refused by the add-on of the worker.' -Because 'a method of a class runs in the runspace that calls it, with the state of its module'
            $State.Ticks | Should -BeGreaterThan 20 -Because 'the window answers meanwhile'
        }

        It 'Gives the error of the operation' {
            $State = @{ Result = $null; Failed = $null; Ticks = 0; Window = $null }
            Invoke-TestOperationWindow -State $State -Start {
                Start-OADUCWindowOperation -Worker $Worker -ScriptBlock { throw 'The operation of the test failed' } -Done { param($Result) $State.Result = $Result; $State.Window.Close() } -Failed { param($ErrorRecord) $State.Failed = $ErrorRecord; $State.Window.Close() }
            }
            $State.Result | Should -BeNullOrEmpty
            $State.Failed | Should -BeOfType ([System.Management.Automation.ErrorRecord])
            $State.Failed.Exception.Message | Should -Be 'The operation of the test failed'
        }

        It 'Refuses a second operation while one runs, and cancels the one running' {
            $State = @{ Result = $null; Failed = $null; Cancelled = $false; Ticks = 0; Window = $null; Second = $null; StoppedAt = $null; Ended = $null }
            Invoke-TestOperationWindow -State $State -Start {
                # In $State: the callbacks run once this block has returned.
                $State.End = { $State.Ended = [datetime]::UtcNow; $State.Window.Close() }
                Start-OADUCWindowOperation -Worker $Worker -ScriptBlock { Start-Sleep -Seconds 120 } -Done { param($Result) $State.Result = 'done'; & $State.End } -Failed { param($ErrorRecord) $State.Failed = $ErrorRecord; & $State.End } -Cancelled { $State.Cancelled = $true; & $State.End }
                try { Start-OADUCWindowOperation -Worker $Worker -ScriptBlock { 1 } -Done { } -Failed { } } catch { $State.Second = $_.Exception.Message }
                # Stopped once it runs in the worker. Not a closure: it calls the module; it finds
                # $State and $Worker in the scopes of the test, which run the loop.
                $State.Stopper = [Avalonia.Threading.DispatcherTimer]::new()
                $State.Stopper.Interval = [TimeSpan]::FromMilliseconds(200)
                $State.Stopper.Add_Tick({
                        if (-not $Worker.Operation -or -not $Worker.Operation.Started) { return }
                        $State.Stopper.Stop()
                        $State.StoppedAt = [datetime]::UtcNow
                        Stop-OADUCWindowOperation -Worker $Worker
                    })
                $State.Stopper.Start()
            }
            $State.Second | Should -BeLike 'An operation of the console runs already*'
            $State.Cancelled | Should -BeTrue
            $State.Result | Should -BeNullOrEmpty
            $State.Failed | Should -BeNullOrEmpty
            ($State.Ended - $State.StoppedAt).TotalSeconds | Should -BeLessThan 10 -Because 'Start-Sleep is stopped, not waited for'
            $Worker.Operation | Should -BeNullOrEmpty -Because 'the worker can run the next one'
        }
    }
}
