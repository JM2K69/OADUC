#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# Configuration of OADUC (Get-OADUCConfiguration): the defaults of the module, the configuration of
# the domain over them (SYSVOL\<domain>\OADUC\Configuration.psd1, here in a directory in memory),
# checked, and the settings of the add-ons kept as they are.
BeforeDiscovery {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

InModuleScope -ModuleName OADUC {
    BeforeAll {
        $SamplePath = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'Samples' 'Directory.sample.json'
        # A domain in memory with the configuration $Content (none when empty), in use.
        function Set-DomainConfiguration {
            param([string]$Content)
            $script:Domain = Import-OADUCDirectory -Path $SamplePath
            if ($Content) { $script:Domain.WriteConfigurationFile([System.Text.Encoding]::UTF8.GetBytes($Content)) }
            Use-OADUCDomainConfiguration -Directory $script:Domain -Force
            $script:Domain
        }
    }
    AfterAll { Use-OADUCDomainConfiguration -Directory $null }

    Describe 'Configuration of OADUC' {
        It 'Has the defaults of the module when the domain has no configuration, or without a domain' {
            Use-OADUCDomainConfiguration -Directory $null
            (Get-OADUCConfiguration).Domain | Should -BeNullOrEmpty
            $Domain = Set-DomainConfiguration $null
            $Read = Get-OADUCConfiguration
            $Read.Domain | Should -Be 'corp.contoso.com'
            $Read.DomainFileExists | Should -BeFalse
            $Read.DefaultPath | Should -BeLike '*Resources*Configuration.psd1'
            $Read.Configuration.Log.Level | Should -Be 'Warning'
            $Read.Configuration.Audit.Enabled | Should -BeTrue
            $Read.Configuration.Audit.Path | Should -BeNullOrEmpty
            $Read.Configuration.View.ShowUnmanaged | Should -BeTrue
        }

        It 'Writes a change to the audit log of its own domain, whichever was read last' {
            $Folders = foreach ($Name in 'read', 'changed') { (New-Item -ItemType Directory -Path (Join-Path $TestDrive "audit-$Name")).FullName }
            $Read, $Changed = foreach ($Folder in $Folders) { Set-DomainConfiguration "@{ Audit = @{ Path = '$Folder' } }" }
            Use-OADUCDomainConfiguration -Directory $Read
            Write-OADUCAuditEntry -Directory $Changed -Action 'SetObject' -Target 'CN=Alice,DC=corp,DC=contoso,DC=com'
            @(Get-ChildItem -LiteralPath $Folders[0]).Count | Should -Be 0
            @(Get-ChildItem -LiteralPath $Folders[1]).Count | Should -Be 1
        }

        It 'Takes the keys of the configuration of the domain, the others keeping their default' {
            $Domain = Set-DomainConfiguration "@{ Log = @{ Level = 'Verbose' }; Audit = @{ Path = '\\files\ad-audit'; Tiers = @{ Tier1 = 'Tier1-Admins' } } }"
            $Read = Get-OADUCConfiguration
            $Read.DomainFileExists | Should -BeTrue
            $Read.DomainPath | Should -BeLike 'SYSVOL\corp.contoso.com\OADUC\Configuration.psd1*'
            $Read.Configuration.Log.Level | Should -Be 'Verbose'
            $Read.Configuration.Log.RetentionDays | Should -Be 30
            $Read.Configuration.Audit.Path | Should -Be '\\files\ad-audit'
            "$($Read.Configuration.Audit.Tiers.Tier1)|$($Read.Configuration.Audit.Tiers.Tier2)|$($Read.Configuration.Audit.RetentionMonths)" | Should -Be 'Tier1-Admins||13'
        }

        It 'Leaves out a configuration that <Case>, and says why' -ForEach @(
            @{ Case = 'needs a newer console'; Content = "@{ Console = @{ MinimumVersion = '99.0' } }"; Message = '*this console is OADUC *, the domain needs 99.0 at least (Console.MinimumVersion)*' }
            @{ Case = 'has a wrong minimum version'; Content = "@{ Console = @{ MinimumVersion = 'latest' } }"; Message = "*Console.MinimumVersion must be a version of OADUC (0.2.0), not 'latest'*" }
            @{ Case = 'has a table where a value is expected'; Content = "@{ Log = @{ Level = @{ Value = 'Verbose' } } }"; Message = '*Log.Level must be Error, Warning, Information or Verbose*' }
            @{ Case = 'has a wrong level of the technical log'; Content = "@{ Log = @{ Level = 'Debug' } }"; Message = "*Log.Level must be Error, Warning, Information or Verbose, not 'Debug'*" }
            @{ Case = 'has a relative folder of the audit log'; Content = "@{ Audit = @{ Path = 'audit' } }"; Message = "*Audit.Path must be a full path (a share: \\server\ad-audit), not 'audit'*" }
            @{ Case = 'has a group name a tier cannot hold'; Content = "@{ Audit = @{ Tiers = @{ Tier1 = 'Admins;Tier1' } } }"; Message = '*Audit.Tiers.Tier1 holds names of groups separated by commas*' }
            @{ Case = 'shows what is not managed with a text'; Content = "@{ View = @{ ShowUnmanaged = 'no' } }"; Message = '*View.ShowUnmanaged must be $true or $false*' }
            @{ Case = 'hides what is not managed for a filter, not groups'; Content = "@{ View = @{ HideUnmanagedFor = 'GG-*' } }"; Message = '*View.HideUnmanagedFor holds names of groups separated by commas*' }
            @{ Case = 'generates another kind of password'; Content = "@{ Password = @{ Kind = 'Pin' } }"; Message = "*Password.Kind must be Password or Passphrase, not 'Pin'*" }
            @{ Case = 'generates passwords too short'; Content = "@{ Password = @{ Length = 6 } }"; Message = '*Password.Length must be a number from 8 to 256*' }
            @{ Case = 'generates passphrases of too few words'; Content = "@{ Password = @{ Words = 2 } }"; Message = '*Password.Words must be a number from 3 to 20*' }
            @{ Case = 'says the symbols with a text'; Content = "@{ Password = @{ Symbols = 'yes' } }"; Message = '*Password.Symbols must be $true or $false*' }
            @{ Case = 'runs code'; Content = "@{ Log = @{ Level = (Get-Date) } }"; Message = ' it is not PowerShell data: Cannot generate a PowerShell object for a ScriptBlock evaluating dynamic expressions*' }
            @{ Case = 'is not PowerShell data'; Content = "@{ Log = "; Message = " it is not PowerShell data: The file 'Configuration.psd1' could not be parsed*" }
        ) {
            $Output = @(Set-DomainConfiguration $Content 3>&1)
            "$($Output | Where-Object { $_ -is [System.Management.Automation.WarningRecord] })" | Should -BeLike "The configuration of the domain SYSVOL\corp.contoso.com\OADUC\Configuration.psd1*is not used:$Message"
            (Get-OADUCConfiguration).Problem | Should -Not -BeNullOrEmpty
            (Get-OADUCConfigurationData).Log.Level | Should -Be 'Warning' -Because 'the defaults apply'
        }

        It 'Leaves out the settings a newer console wrote, uses the others, and keeps them when it saves' {
            $Output = @(Set-DomainConfiguration "@{ Log = @{ Level = 'Error'; Colour = 'blue' }; Future = @{ Mode = 'Strict'; Level = 3 } }" 3>&1)
            "$($Output | Where-Object { $_ -is [System.Management.Automation.WarningRecord] })" | Should -BeLike '*has settings this console does not know, left out*Future.Level, Future.Mode, Log.Colour.'
            (Get-OADUCConfiguration).Problem | Should -BeNullOrEmpty
            (Get-OADUCConfigurationData).Log.Level | Should -Be 'Error' -Because 'the settings it knows are used'
            $script:OADUCConfigurationState.Unknown['Future.Mode'] | Should -Be 'Strict'

            Save-OADUCDomainConfiguration -Directory $script:Domain -Values @{ 'Log.Level' = 'Information' } 3>$null
            $Saved = ConvertFrom-OADUCConfigurationByte -Bytes $script:Domain.ReadConfigurationFile()
            $Saved.Log.Level | Should -Be 'Information'
            $Saved.Log.Colour | Should -Be 'blue' -Because 'the settings of the newer console are kept'
            $Saved.Future.Mode | Should -Be 'Strict'
            $Saved.Future.Level | Should -Be 3
            { Save-OADUCDomainConfiguration -Directory $script:Domain -Values @{ 'Future.Mode' = 'Loose' } } | Should -Throw '*Unknown setting Future.Mode*' -Because 'this console does not set them'
        }

        It 'Keeps the settings of the add-ons as they are, when the configuration is saved too' {
            $Domain = Set-DomainConfiguration "@{ Log = @{ Level = 'Error' }; AddOns = @{ Contoso = @{ Required = `$true; Pattern = '^CHG\d+$' } } }"
            (Get-OADUCConfiguration).Problem | Should -BeNullOrEmpty
            $script:OADUCConfigurationState.Unknown.Count | Should -Be 0 -Because 'the settings of the add-ons are known as they are, each add-on checks its own'
            $Settings = Get-OADUCAddOnConfiguration -Name 'Contoso'
            $Settings.Required | Should -BeTrue
            $Settings.Pattern | Should -Be '^CHG\d+$'
            (Get-OADUCAddOnConfiguration -Name 'Fabrikam').Count | Should -Be 0
            @(Get-OADUCConfigurationSetting | Where-Object Key -Like 'AddOns*') | Should -BeNullOrEmpty -Because 'the settings of the console do not show them'

            # The configuration saved: the settings of the add-ons stay.
            Save-OADUCDomainConfiguration -Directory $Domain -Values @{ 'Log.Level' = 'Information' }
            $Saved = ConvertFrom-OADUCConfigurationByte -Bytes $Domain.ReadConfigurationFile()
            $Saved.Log.Level | Should -Be 'Information'
            $Saved.AddOns.Contoso.Pattern | Should -Be '^CHG\d+$'

            # An add-on writes its own settings, the others as the domain has them.
            Save-OADUCAddOnConfiguration -Directory $Domain -Name 'Fabrikam' -Settings @{ Level = 2 }
            $Saved = ConvertFrom-OADUCConfigurationByte -Bytes $Domain.ReadConfigurationFile()
            $Saved.Log.Level | Should -Be 'Information'
            $Saved.AddOns.Contoso.Required | Should -BeTrue
            $Saved.AddOns.Fabrikam.Level | Should -Be 2
            (Get-OADUCAddOnConfiguration -Name 'Fabrikam').Level | Should -Be 2 -Because 'the configuration is read again'
            Save-OADUCAddOnConfiguration -Directory $Domain -Name 'Fabrikam' -Settings @{ Level = 3 } -WhatIf
            (ConvertFrom-OADUCConfigurationByte -Bytes $Domain.ReadConfigurationFile()).AddOns.Fabrikam.Level | Should -Be 2 -Because '-WhatIf writes nothing'
            $Copy = Get-OADUCAddOnConfiguration -Name 'Fabrikam' -Directory $Domain
            $Copy.Level = 9
            (Get-OADUCAddOnConfiguration -Name 'Fabrikam').Level | Should -Be 2 -Because 'the add-on gets a copy: its change is not a change of the configuration in use'
            Save-OADUCAddOnConfiguration -Directory $Domain -Name 'Fabrikam' -Settings @{ Rule = @{ Required = $true }; Groups = @('Tier1-Admins') }
            $Copy = Get-OADUCAddOnConfiguration -Name 'Fabrikam'
            $Copy.Rule.Required = $false
            $Copy.Groups[0] = 'Other'
            $Kept = Get-OADUCAddOnConfiguration -Name 'Fabrikam'
            $Kept.Rule.Required | Should -BeTrue -Because 'its tables are copied too'
            @($Kept.Groups) | Should -Be @('Tier1-Admins') -Because 'its lists are copied too, a list of one kept a list'
            Save-OADUCAddOnConfiguration -Directory $Domain -Name 'Contoso' -Settings $null
            @((ConvertFrom-OADUCConfigurationByte -Bytes $Domain.ReadConfigurationFile()).AddOns.Keys) | Should -Be @('Fabrikam')

            $Output = @(Set-DomainConfiguration "@{ AddOns = @{ Contoso = 'yes' } }" 3>&1)
            "$($Output | Where-Object { $_ -is [System.Management.Automation.WarningRecord] })" | Should -BeLike '*is not used:*AddOns.Contoso must be a table*'
        }

        It 'Reads the configuration under -WhatIf without leaving its temporary copy' {
            # A command run with -WhatIf reads the domain: the copy of the file to read is not one
            # of its changes, it is deleted all the same.
            $Temp = [System.IO.Path]::GetTempPath()
            $Before = @(Get-ChildItem -LiteralPath $Temp -Filter 'OADUC-*.psd1' -File -ErrorAction SilentlyContinue).FullName
            $WhatIfPreference = $true
            try {
                $Read = ConvertFrom-OADUCConfigurationByte -Bytes ([System.Text.Encoding]::UTF8.GetBytes("@{ Log = @{ Level = 'Error' } }"))
            } finally {
                $WhatIfPreference = $false
            }
            $Read.Log.Level | Should -Be 'Error'
            @(Get-ChildItem -LiteralPath $Temp -Filter 'OADUC-*.psd1' -File -ErrorAction SilentlyContinue | Where-Object FullName -NotIn $Before) | Should -BeNullOrEmpty
        }

        It 'Saves the configuration of the domain, checked first, and reads it again' {
            $Domain = Set-DomainConfiguration $null
            { Save-OADUCDomainConfiguration -Directory $Domain -Values @{ 'Log.Level' = 'Sometimes' } } | Should -Throw '*Log.Level must be Error, Warning, Information or Verbose*'
            $Domain.ReadConfigurationFile() | Should -BeNullOrEmpty -Because 'nothing is written when a value is wrong'
            { Save-OADUCDomainConfiguration -Directory $Domain -Values @{ 'View.ShowUnmanaged' = 'no' } } | Should -Throw '*View.ShowUnmanaged must be True or False*'
            Save-OADUCDomainConfiguration -Directory $Domain -Values @{ 'Log.Level' = 'Verbose'; 'Audit.Path' = '\\files\ad-audit' }
            $Text = [System.Text.Encoding]::UTF8.GetString($Domain.ReadConfigurationFile())
            $Text | Should -BeLike '# Configuration of OADUC for the domain corp.contoso.com, for every console of the domain*'
            (Get-OADUCConfigurationData).Log.Level | Should -Be 'Verbose'
            (Get-OADUCConfigurationData).Audit.Path | Should -Be '\\files\ad-audit'
            Save-OADUCDomainConfiguration -Directory $Domain -Values @{}
            $Text = [System.Text.Encoding]::UTF8.GetString($Domain.ReadConfigurationFile())
            $Text | Should -BeLike '# Configuration of OADUC*@{*}*' -Because 'no value: an empty configuration, the file stays'
            (ConvertFrom-OADUCConfigurationByte -Bytes $Domain.ReadConfigurationFile()).Count | Should -Be 0
            (Get-OADUCConfigurationData).Log.Level | Should -Be 'Warning'
        }

        It 'Creates the configuration of the domain at the first start, for an administrator of the domain only' {
            $Domain = Set-DomainConfiguration $null
            $Domain.IsDomainAdministrator = $false
            Initialize-OADUCDomainConfiguration -Directory $Domain | Should -BeFalse
            $Domain.ReadConfigurationFile() | Should -BeNullOrEmpty -Because 'only an administrator of the domain writes it'
            $Domain.IsDomainAdministrator = $true
            $Domain.IsReadOnly = $true
            Initialize-OADUCDomainConfiguration -Directory $Domain | Should -BeFalse
            $Domain.ReadConfigurationFile() | Should -BeNullOrEmpty
            $Domain.IsReadOnly = $false

            Initialize-OADUCDomainConfiguration -Directory $Domain | Should -BeTrue
            (ConvertFrom-OADUCConfigurationByte -Bytes $Domain.ReadConfigurationFile()).Count | Should -Be 0 -Because 'every setting has its default'
            (Get-OADUCConfiguration).DomainFileExists | Should -BeTrue

            # Created once: the settings saved later are kept.
            Save-OADUCDomainConfiguration -Directory $Domain -Values @{ 'Log.Level' = 'Error' }
            Initialize-OADUCDomainConfiguration -Directory $Domain | Should -BeFalse
            (Get-OADUCConfigurationData).Log.Level | Should -Be 'Error'
        }

        It 'Leaves a configuration that cannot be read as it is' {
            $Domain = Set-DomainConfiguration 'not data ('
            Initialize-OADUCDomainConfiguration -Directory $Domain 3>$null | Should -BeFalse
            [System.Text.Encoding]::UTF8.GetString($Domain.ReadConfigurationFile()) | Should -Be 'not data ('
        }

        It 'Knows an administrator of the domain by the SIDs of Domain Admins, Enterprise Admins or Administrators' -ForEach @(
            @{ Sids = @('S-1-5-21-1-2-3-1105', 'S-1-5-21-1-2-3-512'); Expected = $true }
            @{ Sids = @('S-1-5-21-1-2-3-1105', 'S-1-5-21-9-8-7-519'); Expected = $true }
            @{ Sids = @('S-1-5-21-1-2-3-1105', 'S-1-5-32-544'); Expected = $true }
            @{ Sids = @('S-1-5-21-1-2-3-1105', 'S-1-5-21-1-2-3-513', 'S-1-5-21-1-2-3-5120'); Expected = $false }
        ) {
            Mock Get-OADUCAccountGroupSid { , [string[]]$Sids }
            Test-OADUCDomainAdministrator -Connection 'ldap' -DomainDistinguishedName 'DC=contoso,DC=com' -Account 'CONTOSO\user1' | Should -Be $Expected
        }

        It 'Is not an administrator when its groups cannot be read, or without an account' {
            Mock Get-OADUCAccountGroupSid { throw 'no access' }
            Test-OADUCDomainAdministrator -Connection 'ldap' -DomainDistinguishedName 'DC=contoso,DC=com' -Account 'CONTOSO\user1' | Should -BeFalse
            Test-OADUCDomainAdministrator -Connection 'ldap' -DomainDistinguishedName 'DC=contoso,DC=com' -Account 'Anonymous' | Should -BeFalse
        }

        It 'Hides what an account does not manage for the members of the groups the domain names, or for every account' {
            $Domain = Set-DomainConfiguration "@{ View = @{ HideUnmanagedFor = 'GG-Unknown, GG-Paris-Helpdesk' } }"
            Test-OADUCUnmanagedHidden -Directory $Domain | Should -BeFalse -Because 'an administrator of the domain sees it all'
            Test-OADUCUnmanagedHidden -Directory $null | Should -BeFalse
            $Domain.ManagerSids = Get-OADUCMemoryManagerSid -Directory $Domain -Principal 'GG-Paris-Helpdesk'
            Test-OADUCUnmanagedHidden -Directory $Domain | Should -BeTrue -Because 'the account is a member of GG-Paris-Helpdesk, the unknown group left out'
            $Domain = Set-DomainConfiguration "@{ View = @{ HideUnmanagedFor = 'GG-Tier0-Admins' } }"
            $Domain.ManagerSids = Get-OADUCMemoryManagerSid -Directory $Domain -Principal 'GG-Paris-Helpdesk'
            Test-OADUCUnmanagedHidden -Directory $Domain | Should -BeFalse -Because 'the account is not a member of GG-Tier0-Admins'
            $Domain = Set-DomainConfiguration "@{ View = @{ ShowUnmanaged = `$false } }"
            $Domain.ManagerSids = Get-OADUCMemoryManagerSid -Directory $Domain -Principal 'GG-Paris-Helpdesk'
            Test-OADUCUnmanagedHidden -Directory $Domain | Should -BeTrue -Because 'every account sees only what it manages'
        }

        It 'Describes each setting as the window of the configuration edits it: its kind, its values, whether it holds groups' {
            Use-OADUCDomainConfiguration -Directory $null
            $Settings = @{}
            foreach ($Setting in Get-OADUCConfigurationSetting) { $Settings[$Setting.Key] = $Setting }
            "$($Settings['Password.Kind'].Kind) $(@($Settings['Password.Kind'].Choices) -join ',')" | Should -Be 'Choice Password,Passphrase'
            $Settings['View.ShowUnmanaged'].Kind | Should -Be 'Bool'
            @($Settings.Values | Where-Object IsGroupList | ForEach-Object Key | Sort-Object) | Should -Be @(
                'Audit.Purgers', 'Audit.Readers', 'Audit.TierReaders.Tier1', 'Audit.TierReaders.Tier2', 'Audit.Tiers.Tier1', 'Audit.Tiers.Tier2', 'View.HideUnmanagedFor')
            $Settings['View.HideUnmanagedFor'].Description | Should -BeLike 'Groups whose members see only what they manage, *'
        }

        It 'Reads the configuration of the domain of the directory used, not of another' {
            $First = Set-DomainConfiguration "@{ Log = @{ Level = 'Error' } }"
            $Second = Import-OADUCDirectory -Path $SamplePath
            Use-OADUCDomainConfiguration -Directory $Second
            (Get-OADUCConfigurationData).Log.Level | Should -Be 'Warning' -Because 'the directory read last has no configuration'
            Use-OADUCDomainConfiguration -Directory $First
            (Get-OADUCConfigurationData).Log.Level | Should -Be 'Error'
        }

        It 'Reads and writes the configuration in the SYSVOL share of the domain controller' {
            $Directory = [OADUCLdapDirectory]::new('contoso.com', 'DC=contoso,DC=com', 'dc1.contoso.com', 'Samba AD')
            $Directory.GetConfigurationPath() | Should -Be '\\dc1.contoso.com\SYSVOL\contoso.com\OADUC\Configuration.psd1'
            Mock Read-OADUCSysvolItem { , [byte[]](64, 123, 125) }
            Mock Write-OADUCSysvolItem { }
            Mock Remove-OADUCSysvolItem { }
            Mock Invoke-OADUCAddOnBeforeChange { }
            Mock Write-OADUCAuditEntry { }
            [System.Text.Encoding]::ASCII.GetString($Directory.ReadConfigurationFile()) | Should -Be '@{}'
            Should -Invoke Read-OADUCSysvolItem -Times 1 -Exactly -ParameterFilter { $Share -eq 'SYSVOL' -and $Path -eq 'contoso.com\OADUC\Configuration.psd1' }
            $Directory.WriteConfigurationFile([byte[]](1, 2))
            Should -Invoke Write-OADUCSysvolItem -Times 1 -Exactly -ParameterFilter { $Share -eq 'SYSVOL' -and $Base -eq 'contoso.com' -and $Path -eq 'OADUC\Configuration.psd1' }
            Should -Invoke Write-OADUCAuditEntry -Times 1 -Exactly -ParameterFilter { $Action -eq 'SaveConfiguration' -and $Target -eq '\\dc1.contoso.com\SYSVOL\contoso.com\OADUC\Configuration.psd1' }
            $Directory.WriteConfigurationFile($null)
            Should -Invoke Remove-OADUCSysvolItem -Times 1 -Exactly -ParameterFilter { $Path -eq 'contoso.com\OADUC\Configuration.psd1' }

            Mock Write-OADUCSysvolItem { throw 'smbclient //dc1/SYSVOL failed: NT_STATUS_ACCESS_DENIED' }
            $Directory.Account = 'CONTOSO\tech1'
            { Save-OADUCDomainConfiguration -Directory $Directory -Values @{ 'Log.Level' = 'Error' } } |
                Should -Throw -ExpectedMessage 'The account CONTOSO\tech1 cannot write the configuration of the domain*only the administrators of the domain can*'
        }
    }
}
