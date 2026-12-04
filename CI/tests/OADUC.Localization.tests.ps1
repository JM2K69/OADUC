#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# Language of the interface: every text of the code has its translation in each file of
# Resources/Strings, with the same values ({0}...), and the windows parse once translated.
BeforeDiscovery {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

InModuleScope -ModuleName OADUC {
    # Evaluated during discovery, here: the variables of BeforeDiscovery are not visible in InModuleScope.
    $Languages = @(Get-ChildItem (Join-Path $PSScriptRoot '..' '..' 'OADUC' 'Resources' 'Strings') -Filter '*.psd1' | ForEach-Object { @{ Language = $_.BaseName; File = $_.FullName } })

    Describe 'Texts of the interface' {
        BeforeAll {
            . (Join-Path $PSScriptRoot 'OADUCTextKey.ps1')
            $Keys = Get-OADUCTextKey -Path (Join-Path $PSScriptRoot '..' '..' 'Code' 'Functions')
            # The keys the code gives by a value (Get-OADUCText $state): the actions, checks and
            # tiers of the audit log, the classes of the objects.
            foreach ($Key in $script:OADUCAuditActionText.Values) { [void]$Keys.Add($Key) }
            foreach ($Texts in $script:OADUCAuditCheckText.Values) { foreach ($Key in $Texts) { [void]$Keys.Add($Key) } }
            foreach ($Key in $script:OADUCObjectClassText.Values) { [void]$Keys.Add($Key) }
            [void]$Keys.Add('Unassigned')
            # The DHCP: the columns of each kind of node, the states of a scope, the levels and
            # names of the options.
            foreach ($Kind in 'Root', 'Server', 'Scope', 'Pool', 'Leases', 'Reservations', 'Policies', 'Definitions', 'Classes', 'Options') { foreach ($Key in (Get-OADUCDhcpColumn -Kind $Kind)) { if ($Key) { [void]$Keys.Add($Key) } } }
            foreach ($Key in 'Active', 'Inactive', 'Server', 'Scope', 'Reservation') { [void]$Keys.Add($Key) }
            foreach ($Definition in $script:OADUCDhcpOptionDefinition) { [void]$Keys.Add($Definition.Name) }
            # The checks of the settings of a PSO, said in the language of the interface
            # (Test-OADUCPasswordPolicy -Localized).
            $Checks = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot '..' '..' 'Code' 'Functions' 'Private' 'OADUCPasswordPolicy.ps1')
            foreach ($Match in [regex]::Matches($Checks, "\`$problems\.Add\('((?:[^']|'')+)'\)")) { [void]$Keys.Add($Match.Groups[1].Value.Replace("''", "'")) }
            # The names of the pages of the properties and the labels of their fields, translated by
            # the window, and the words of the values the pages give by a value.
            foreach ($Class in 'user', 'contact', 'group', 'computer', 'organizationalUnit', 'container') {
                $Attributes = [System.Collections.Generic.Dictionary[string, object[]]]::new([System.StringComparer]::OrdinalIgnoreCase)
                $Attributes['objectClass'] = [object[]]@('top', $Class)
                # A computer with LAPS: its page.
                if ($Class -eq 'computer') { $Attributes['msLAPS-PasswordExpirationTime'] = [object[]]@('0') }
                foreach ($Page in New-OADUCPropertyPage -Attributes $Attributes -DomainName 'corp.contoso.com' -Protected $true) {
                    [void]$Keys.Add($Page.Name)
                    # The page Attributes shows the names of the attributes as they are.
                    if ($Page.Name -ne 'Attributes') { foreach ($Field in $Page.Fields) { [void]$Keys.Add($Field.Label) } }
                }
            }
            # The descriptions of the settings the window of the configuration shows: the comments
            # of Resources/Configuration.psd1 (the roles are defined by the console Delegation).
            foreach ($Setting in Get-OADUCConfigurationSetting) { if ($Setting.Description -and $Setting.Key -ne 'Delegation.Roles') { [void]$Keys.Add($Setting.Description) } }
            foreach ($Key in 'Attribute', 'Value', 'Attributes', 'Global', 'Domain Local', 'Universal', 'Security', 'Distribution', 'Workstation or server', 'Domain controller', 'Read-only domain controller') {
                [void]$Keys.Add($Key)
            }
        }
        AfterAll { $null = Set-OADUCLanguage -Language 'en-US' }

        It 'Finds the texts of the code and of the XAML' {
            $Keys.Count | Should -BeGreaterThan 100
            $Keys | Should -Contain 'Choose a console' -Because 'a text of Get-OADUCText'
            $Keys | Should -Contain 'Export to CSV...' -Because 'a text of the XAML'
            $Keys | Should -Contain 'Light mode' -Because 'a text an if gives'
            $Keys | Should -Contain 'Account is disabled' -Because 'a label of a page of the properties'
        }

        It 'Has a translation of every text in <Language>' -ForEach $Languages {
            $Texts = Import-PowerShellDataFile -LiteralPath $File -SkipLimitCheck
            @($Keys | Where-Object { -not $Texts.ContainsKey($_) } | Sort-Object) | Should -BeNullOrEmpty
            @($Texts.Keys | Where-Object { -not $Texts[$_] }) | Should -BeNullOrEmpty -Because 'an empty text would hide the English one'
        }

        It 'Keeps the values of each text in <Language>' -ForEach $Languages {
            $Texts = Import-PowerShellDataFile -LiteralPath $File -SkipLimitCheck
            $Different = foreach ($Key in $Texts.Keys) {
                $Expected = @([regex]::Matches($Key, '\{\d+\}').Value | Sort-Object -Unique) -join ','
                $Actual = @([regex]::Matches($Texts[$Key], '\{\d+\}').Value | Sort-Object -Unique) -join ','
                if ($Expected -ne $Actual) { "$Key => $($Texts[$Key])" }
                else { try { $null = $Texts[$Key] -f @(0..9) } catch { "$Key => $($Texts[$Key]) (not a format)" } }
            }
            @($Different) | Should -BeNullOrEmpty
        }

        It 'Parses the windows once translated in <Language>' -ForEach $Languages {
            $null = Set-OADUCLanguage -Language $Language
            foreach ($Xaml in (Get-OADUCLauncherWindowXaml), (Get-OADUCAuditLogWindowXaml), (Get-OADUCUsersWindowXaml), (Get-OADUCPropertiesWindowXaml), (Get-OADUCResetPasswordWindowXaml), (Get-OADUCNewObjectWindowXaml), (Get-OADUCObjectActionWindowXaml), (Get-OADUCSelectObjectWindowXaml), (Get-OADUCPasswordPolicyWindowXaml), (Get-OADUCPasswordPolicyEditorXaml), (Get-OADUCResultantPasswordWindowXaml), (Get-OADUCConfigurationConsoleXaml), (Get-OADUCDhcpManagerWindowXaml), (Get-OADUCDhcpScopeWindowXaml), (Get-OADUCDhcpReservationWindowXaml), (Get-OADUCDhcpOptionWindowXaml), (Get-OADUCDhcpFieldWindowXaml)) {
                { [xml](ConvertTo-OADUCLocalizedXaml -Xaml $Xaml) } | Should -Not -Throw
            }
        }
    }

    Describe 'Language of the interface' {
        AfterEach { $null = Set-OADUCLanguage -Language 'en-US' }

        It 'Uses the file of the culture, else of its language, else English' {
            Set-OADUCLanguage -Language 'fr-FR' | Should -Be 'fr-FR'
            Get-OADUCText 'Refresh' | Should -Be 'Actualiser'
            Set-OADUCLanguage -Language 'fr-CA' | Should -Be 'fr-FR'
            Set-OADUCLanguage -Language 'de-DE' | Should -Be 'en-US'
            Get-OADUCText 'Refresh' | Should -Be 'Refresh'
            Set-OADUCLanguage -Language '' | Should -Be 'en-US'
            Set-OADUCLanguage -Language 'not-a-culture' 3>$null | Should -Be 'en-US'
            @(Get-OADUCLanguage) | Should -Be @('en-US', 'fr-FR')
        }

        It 'Puts the values in the text, a 0 or an empty value too' {
            Get-OADUCText '{0} change(s) shown, {1} in the log' 0 0 | Should -Be '0 change(s) shown, 0 in the log'
            Get-OADUCText 'Domain {0}' '' | Should -Be 'Domain '
            $null = Set-OADUCLanguage -Language 'fr-FR'
            Get-OADUCText 'Domain {0}' 'corp.contoso.com' | Should -Be 'Domaine corp.contoso.com'
            Get-OADUCText 'A text without translation' | Should -Be 'A text without translation'
            Get-OADUCText 'AUDIT LOG' | Should -Be "Journal d'audit" -Because 'the keys of a psd1 do not depend on the case'
        }

        It 'Translates the texts of the XAML, not the bindings, and escapes them' {
            $null = Set-OADUCLanguage -Language 'fr-FR'
            $Xaml = ConvertTo-OADUCLocalizedXaml -Xaml "<StackPanel><TextBlock Text='Refresh'/><TextBlock Text='{Binding Name}'/><Button Content='Audit Log'/></StackPanel>"
            $Document = [xml]$Xaml
            $Document.StackPanel.TextBlock[0].Text | Should -Be 'Actualiser'
            $Document.StackPanel.TextBlock[1].Text | Should -Be '{Binding Name}'
            $Document.StackPanel.Button.Content | Should -Be "Journal d'audit"
        }

        It 'Names the class of an object in the language of the interface, or as it is when unknown' {
            Get-OADUCObjectClassText -ObjectClass 'user' | Should -Be 'User'
            Get-OADUCObjectClassText -ObjectClass 'msDS-GroupManagedServiceAccount' | Should -Be 'Group managed service account'
            Get-OADUCObjectClassText -ObjectClass 'nisMap' | Should -Be 'nisMap'
            Get-OADUCObjectClassText -ObjectClass '' | Should -Be ''
            $null = Set-OADUCLanguage -Language 'fr-FR'
            Get-OADUCObjectClassText -ObjectClass 'organizationalUnit' | Should -Be "Unit$([char]0xE9) d'organisation"
            Get-OADUCObjectClassText -ObjectClass 'computer' | Should -Be 'Ordinateur'
        }
    }
}
