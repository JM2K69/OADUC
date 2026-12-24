#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# Audit log: each change a domain accepted is a line of the log, read by Get-OADUCAuditLog.
BeforeDiscovery {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

InModuleScope -ModuleName OADUC {
    Describe 'Audit log of the changes' {
        BeforeEach {
            $script:Log = Join-Path $TestDrive "audit-$([guid]::NewGuid())"
            Mock Get-OADUCAuditPath { $script:Log }
            $Directory = [OADUCLdapDirectory]::new('contoso.com', 'DC=contoso,DC=com', 'dc1.contoso.com', 'Samba AD')
            $Directory.Account = 'CONTOSO\admin1'
            # The configuration of the domain, written to SYSVOL: the change of OADUC lot 0 makes.
            Mock Write-OADUCSysvolItem { }
            Mock Remove-OADUCSysvolItem { }
            # A change of an object of the directory, as the consoles will log it.
            function Save-TestObjectChange {
                param([string]$Action, [string]$Name, [hashtable]$Details = @{})
                Write-OADUCAuditEntry -Directory $Directory -Action $Action -Target "CN=$Name,OU=Users,DC=contoso,DC=com" -ObjectClass 'user' -ObjectName $Name -Details $Details
            }
        }
        AfterEach { Remove-Item -LiteralPath (Get-OADUCAuditSpoolPath) -Force -ErrorAction SilentlyContinue }

        It 'Writes a change once the domain accepted it: when, who, from where, what, on what' {
            $Directory.WriteConfigurationFile([byte[]](64, 123, 125))
            Save-TestObjectChange -Action 'SetUser' -Name 'alice' -Details @{ Enabled = $false }

            $Entries = @(Get-OADUCAuditLog)
            $Entries.Count | Should -Be 2
            $Entries[0].Action | Should -Be 'SetUser' -Because 'the newest first'
            $Entries[0].ObjectClass | Should -Be 'user'
            $Entries[0].ObjectName | Should -Be 'alice'
            $Entries[0].Details.Enabled | Should -BeFalse
            $Entries[1].Action | Should -Be 'SaveConfiguration'
            $Entries[1].Target | Should -Be '\\dc1.contoso.com\SYSVOL\contoso.com\OADUC\Configuration.psd1'
            $Entries[1].Details.Removed | Should -BeFalse
            $Entries[1].Account | Should -Be 'CONTOSO\admin1'
            $Entries[1].Server | Should -Be 'dc1.contoso.com'
            $Entries[1].Computer | Should -Be ([Environment]::MachineName)
            $Entries[1].Time | Should -BeGreaterThan ([datetime]::UtcNow.AddMinutes(-1))
            @(Get-ChildItem $script:Log).Name | Should -Be @("contoso.com-$([datetime]::UtcNow.ToString('yyyy-MM')).jsonl")
        }

        It 'Writes nothing when the domain refused the change' {
            Mock Write-OADUCSysvolItem { throw 'smbclient //dc1/SYSVOL failed: NT_STATUS_ACCESS_DENIED' }
            { $Directory.WriteConfigurationFile([byte[]](64, 123, 125)) } | Should -Throw
            @(Get-OADUCAuditLog).Count | Should -Be 0
        }

        It 'Keeps the change when the log cannot be written, and says so' {
            # A file where the folder should be.
            Set-Content -LiteralPath $script:Log -Value 'not a folder'
            $Warnings = @(Save-TestObjectChange -Action 'SetUser' -Name 'alice' -Details @{ Enabled = $false } 3>&1)
            "$Warnings" | Should -BeLike '*is done, but not written to the audit log yet*1 change(s) wait in*audit-waiting.jsonl, written with the next change.'
            @(Read-OADUCAuditSpool).Count | Should -Be 1 -Because 'it waits in the local file'

            # The folder back: the change that waited is written before the next one, in their order.
            Remove-Item -LiteralPath $script:Log -Force
            $Warnings = @(Save-TestObjectChange -Action 'SetUser' -Name 'alice' -Details @{ Enabled = $true } 3>&1)
            $Warnings | Should -BeNullOrEmpty
            @(Read-OADUCAuditSpool) | Should -BeNullOrEmpty
            @((Get-OADUCAuditLog | Sort-Object Time).Details.Enabled) | Should -Be @($false, $true)
        }

        It 'Writes a change to the log of the system first, even when the audit log cannot be written' {
            Mock Write-OADUCAuditSystemLog { }
            Set-Content -LiteralPath $script:Log -Value 'not a folder'
            $null = @(Save-TestObjectChange -Action 'SetUser' -Name 'alice' 3>&1)
            Should -Invoke Write-OADUCAuditSystemLog -Times 1 -Exactly
        }

        It 'Chains each line to the previous one of its file, and finds a line changed in the middle' {
            foreach ($Enabled in $true, $false, $true) { Save-TestObjectChange -Action 'SetUser' -Name 'alice' -Details @{ Enabled = $Enabled } }
            $File = (Get-ChildItem -LiteralPath $script:Log -File)[0].FullName
            $Lines = [System.IO.File]::ReadAllLines($File)
            $Lines[0] | Should -BeLike '{"Seq":1,"PrevHash":"",*'
            $Lines[1] | Should -BeLike ('{"Seq":2,"PrevHash":"' + (Get-OADUCAuditLineHash -Line $Lines[0]) + '",*')
            @((Get-OADUCAuditLog).Check | Sort-Object -Unique) | Should -Be @('Verified')

            # The second line changed with another tool: the line after it says so.
            [System.IO.File]::WriteAllLines($File, [string[]]@($Lines[0], ($Lines[1] -replace '"Enabled":false', '"Enabled":true'), $Lines[2]))
            $Read = @(Get-OADUCAuditLog | Sort-Object Time)
            @($Read.Check) | Should -Be @('Verified', 'Verified', 'Altered')
            # A line removed: the same.
            [System.IO.File]::WriteAllLines($File, [string[]]@($Lines[0], $Lines[2]))
            @((Get-OADUCAuditLog | Sort-Object Time).Check) | Should -Be @('Verified', 'Altered')
        }

        It 'Checks the tier of an entry with the folder of its file, and its account with the owner of its file' {
            $Folder = Join-Path $script:Log 'Tier1'
            $null = New-Item -ItemType Directory -Path $Folder -Force
            $Make = {
                param([string]$Tier, [string]$Sid, [string]$ImportedBySid)
                $Entry = [ordered]@{ Format = 'OADUC.Audit/1'; Time = [datetime]::UtcNow.ToString('o'); Domain = 'contoso.com'; Account = 'CONTOSO\tiers1'; AccountSid = $Sid; Action = 'SetUser'; Target = 'CN=alice,OU=Users'; Tier = $Tier; Details = @{} }
                if ($ImportedBySid) { $Entry.ImportedBy = 'CONTOSO\admin1'; $Entry.ImportedBySid = $ImportedBySid }
                Add-OADUCAuditChain -Line (ConvertTo-Json -InputObject $Entry -Compress) -Previous $null
            }
            $Cases = [ordered]@{
                'right.jsonl' = (& $Make 'Tier1' 'S-1-5-21-1-2-3-1105' $null)
                'tier.jsonl' = (& $Make 'Tier0' 'S-1-5-21-1-2-3-1105' $null)
                'owner.jsonl' = (& $Make 'Tier1' 'S-1-5-21-1-2-3-1106' $null)
                'imported.jsonl' = (& $Make 'Tier1' 'S-1-5-21-1-2-3-1106' 'S-1-5-21-1-2-3-1105')
                'old.jsonl' = '{"Format":"OADUC.Audit/1","Time":"2026-10-01T10:00:00.0000000Z","Domain":"contoso.com","Account":"CONTOSO\\tiers1","Action":"SetUser","Target":"CN=alice,OU=Users","Tier":"Tier1","Details":{}}'
            }
            $Owners = @{}
            $Files = foreach ($Name in $Cases.Keys) {
                $Path = Join-Path $Folder $Name
                [System.IO.File]::WriteAllText($Path, $Cases[$Name] + "`n")
                $Owners[$Path] = 'S-1-5-21-1-2-3-1105'
                [System.IO.FileInfo]::new($Path)
            }
            $Read = @(Read-OADUCAuditFile -File $Files -Owner $Owners)
            $Check = @{}
            foreach ($Entry in $Read) { $Check[$Entry.File] = $Entry.Check }
            $Check['right.jsonl'] | Should -Be 'Verified'
            $Check['tier.jsonl'] | Should -Be 'TierMismatch' -Because 'a line of Tier 0 in the folder of Tier 1'
            $Check['owner.jsonl'] | Should -Be 'OwnerMismatch' -Because 'another account owns its file'
            $Check['imported.jsonl'] | Should -Be 'Verified' -Because 'the account that imported it owns the file'
            $Check['old.jsonl'] | Should -Be 'NotChained'

            # A file an administrator made belongs to Administrators: right for a line of Tier 0 only.
            $Admins = Join-Path $script:Log 'Tier0'
            $null = New-Item -ItemType Directory -Path $Admins -Force
            $Tier0 = Join-Path $Admins 'admin.jsonl'
            [System.IO.File]::WriteAllText($Tier0, (& $Make 'Tier0' 'S-1-5-21-1-2-3-500' $null) + "`n")
            $Tier1 = Join-Path $Folder 'not-admin.jsonl'
            [System.IO.File]::WriteAllText($Tier1, (& $Make 'Tier1' 'S-1-5-21-1-2-3-1105' $null) + "`n")
            $Read = @(Read-OADUCAuditFile -File ([System.IO.FileInfo]::new($Tier0)), ([System.IO.FileInfo]::new($Tier1)) -Owner @{ $Tier0 = 'S-1-5-32-544'; $Tier1 = 'S-1-5-32-544' })
            ($Read | Where-Object File -EQ 'admin.jsonl').Check | Should -Be 'Verified'
            ($Read | Where-Object File -EQ 'not-admin.jsonl').Check | Should -Be 'OwnerMismatch'
            Get-OADUCAuditCheckText -Check 'Altered' | Should -Be 'Altered'
            Get-OADUCAuditCheckText -Check 'Altered' -Reason | Should -BeLike 'A line before it in its file was changed or removed*'
        }

        It 'Leaves out the lines of another tool, as a reader of HGPM leaves out those of OADUC' {
            Save-TestObjectChange -Action 'SetUser' -Name 'alice'
            $File = (Get-ChildItem -LiteralPath $script:Log -File)[0].FullName
            $Hgpm = '{"Format":"PSGPOTools.Audit/1","Time":"2026-10-01T10:00:00.0000000Z","Domain":"contoso.com","Account":"CONTOSO\\admin1","Action":"NewGpo","Target":"CN={1}","Details":{}}'
            # Written as HGPM writes it: the line and a line feed.
            [System.IO.File]::AppendAllText($File, (Add-OADUCAuditChain -Line $Hgpm -Previous (Get-OADUCAuditLastLine -File $File)) + "`n")
            Save-TestObjectChange -Action 'SetUser' -Name 'bob'
            $Entries = @(Get-OADUCAuditLog)
            @($Entries.ObjectName) | Should -Be @('bob', 'alice')
            @($Entries.Check | Sort-Object -Unique) | Should -Be @('Verified') -Because 'the chain goes through the line of the other tool'
        }

        It 'Filters on the name of the object, the action, the account and the dates, and skips a damaged line' {
            Save-TestObjectChange -Action 'SetUser' -Name 'alice'
            $Directory.WriteConfigurationFile([byte[]](64, 123, 125))
            Add-Content -LiteralPath (Get-ChildItem $script:Log -File)[0].FullName -Value '{ damaged'

            @(Get-OADUCAuditLog -Name 'ali*' 3>$null).Action | Should -Be @('SetUser')
            @(Get-OADUCAuditLog -Action 'Save*' 3>$null).Action | Should -Be @('SaveConfiguration')
            @(Get-OADUCAuditLog -Action 'Set*', 'Save*' 3>$null).Count | Should -Be 2
            @(Get-OADUCAuditLog -Account 'CONTOSO\other' 3>$null).Count | Should -Be 0
            @(Get-OADUCAuditLog -After (Get-Date).AddMinutes(1) 3>$null).Count | Should -Be 0
            @(Get-OADUCAuditLog -Before (Get-Date).AddMinutes(1) 3>$null).Count | Should -Be 2
            "$(@(Get-OADUCAuditLog 3>&1 | Where-Object { $_ -is [System.Management.Automation.WarningRecord] }))" | Should -BeLike '*is not an entry of the audit log*'
        }

        It 'Is on by default, and writes nothing once Audit.Enabled is $false in the configuration of the domain' {
            (Get-OADUCConfigurationData).Audit.Enabled | Should -BeTrue
            $Before = $script:OADUCConfigurationState
            try {
                # The configuration of this domain: a change reads the one of the domain changed.
                $script:OADUCConfigurationState = $Before.Clone()
                $script:OADUCConfigurationState.Directory = $Directory
                $script:OADUCConfigurationState.Override = @{ Audit = @{ Enabled = $false } }
                $Directory.WriteConfigurationFile([byte[]](64, 123, 125))
                @(Get-OADUCAuditLog).Count | Should -Be 0
                Should -Invoke Write-OADUCSysvolItem -Times 1 -Exactly -Because 'the change is made, only not logged'
                (Get-OADUCConfigurationSetting | Where-Object Key -EQ 'Audit.Enabled').Kind | Should -Be 'Bool' -Because 'the settings of the console offer it'
            } finally {
                $script:OADUCConfigurationState = $Before
            }
        }

        It 'Names the actions, shows the details and exports the changes to CSV' {
            Save-TestObjectChange -Action 'SetUser' -Name 'alice' -Details @{ Enabled = $false; Groups = @('Sales', 'Lyon') }
            $Entry = Get-OADUCAuditLog | Select-Object -First 1
            Get-OADUCAuditActionText -Action 'SaveConfiguration' | Should -Be 'Configuration saved'
            Get-OADUCAuditActionText -Action 'SomethingNew' | Should -Be 'SomethingNew'
            $Lines = (Format-OADUCAuditDetail -Details $Entry.Details) -split [Environment]::NewLine
            $Lines | Should -Contain 'Enabled: False'
            $Lines | Should -Contain 'Groups: ["Sales","Lyon"]'
            # Every action the module writes has its name.
            $Written = @(Select-String -Path (Join-Path $PSScriptRoot '..' '..' 'Code' '*' '*.ps1'), (Join-Path $PSScriptRoot '..' '..' 'Code' '*' '*' '*.ps1') -Pattern "-Action '(\w+)'" -AllMatches | ForEach-Object { $_.Matches } | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
            @($Written | Where-Object { -not $script:OADUCAuditActionText.Contains($_) }) | Should -BeNullOrEmpty

            $Csv = Join-Path $TestDrive 'export\audit.csv'
            $File = Export-OADUCAuditLogCsv -Entry @($Entry) -Path $Csv
            $File.FullName | Should -Be (Get-Item -LiteralPath $Csv).FullName
            $Read = @(Import-Csv -LiteralPath $Csv)
            $Read.Count | Should -Be 1
            $Read[0].Action | Should -Be 'SetUser'
            $Read[0].ObjectClass | Should -Be 'user'
            $Read[0].ObjectName | Should -Be 'alice'
            $Read[0].Time | Should -Be $Entry.Time.ToUniversalTime().ToString('o')
            ($Read[0].Details | ConvertFrom-Json).Enabled | Should -BeFalse
        }
    }

    Describe 'Audit.Path of the configuration' {
        It 'Refuses a relative path, takes a share written as on Windows or on Linux' {
            $Base = Import-PowerShellDataFile (Get-OADUCDefaultConfigurationPath)
            $Errors = @(Test-OADUCConfiguration -Configuration (Merge-OADUCConfiguration -Base $Base -Override @{ Audit = @{ Path = 'audit' } }))
            "$Errors" | Should -BeLike '*Audit.Path must be a full path*'
            foreach ($Share in '\\files\ad-audit', '//files/ad-audit/logs') {
                @(Test-OADUCConfiguration -Configuration (Merge-OADUCConfiguration -Base $Base -Override @{ Audit = @{ Path = $Share } })) | Should -BeNullOrEmpty
            }
            Get-OADUCAuditShare -Path '//files/ad-audit/logs/2026' | Should -BeLike '*Server=files; Share=ad-audit; Folder=logs\2026*'
            Get-OADUCAuditShare -Path '\\files\ad-audit' | Should -BeLike '*Folder=}'
            Get-OADUCAuditShare -Path '/srv/ad-audit' | Should -BeNullOrEmpty
        }
    }

    Describe 'Central audit log, a folder per tier' {
        BeforeEach {
            $script:Central = Join-Path $TestDrive "central-$([guid]::NewGuid())"
            $script:Before = $script:OADUCConfigurationState
            $script:OADUCConfigurationState = $script:Before.Clone()
            $script:OADUCConfigurationState.Override = @{ Audit = @{ Path = $script:Central; Tiers = @{ Tier1 = 'AD-Tier1-Admins'; Tier2 = 'AD-Tier2-Admins' }; Readers = 'AD-Auditors' } }
            $Directory = [OADUCLdapDirectory]::new('contoso.com', 'DC=contoso,DC=com', 'dc1.contoso.com', 'Samba AD')
            $script:OADUCConfigurationState.Directory = $Directory
            $Directory.Account = 'CONTOSO\tiers1'
            $Directory.IsDomainAdministrator = $false
        }
        AfterEach { $script:OADUCConfigurationState = $script:Before }

        It 'Finds the tier of the account in its groups: Tier 0 the administrators of the domain, then Audit.Tiers' {
            Mock Get-OADUCAccountGroupSid { , [string[]]@('S-1-5-21-1-2-3-1105', 'S-1-5-21-1-2-3-2001') }
            Mock Find-OADUCDomainAccount {
                switch ($Name) {
                    'AD-Tier1-Admins' { [pscustomobject]@{ Name = $Name; Sid = 'S-1-5-21-1-2-3-2001' } }
                    'AD-Tier2-Admins' { [pscustomobject]@{ Name = $Name; Sid = 'S-1-5-21-1-2-3-2002' } }
                    default { throw "No account named '$Name' in the domain." }
                }
            }
            $Connection = [pscustomobject]@{}
            Update-OADUCAuditTier -Connection $Connection -Directory $Directory
            $Directory.AuditTier | Should -Be 'Tier1'
            $Directory.IsDomainAdministrator = $true
            Update-OADUCAuditTier -Connection $Connection -Directory $Directory
            $Directory.AuditTier | Should -Be 'Tier0'
            $Directory.IsDomainAdministrator = $false
            # Another account of the domain: an administrator by the SIDs of its groups.
            Mock Get-OADUCAccountGroupSid { , [string[]]@('S-1-5-21-1-2-3-1107', 'S-1-5-21-1-2-3-512') }
            Get-OADUCAuditAccountTier -Connection $Connection -Directory $Directory -Account 'CONTOSO\admin2' | Should -Be 'Tier0'
            Mock Get-OADUCAccountGroupSid { , [string[]]@('S-1-5-21-1-2-3-1106') }
            $script:OADUCConfigurationState.Override.Audit.Tiers.Tier2 = 'AD-Missing, AD-Tier2-Admins'
            $Warnings = @(Update-OADUCAuditTier -Connection $Connection -Directory $Directory 3>&1)
            $Directory.AuditTier | Should -Be 'Unassigned' -Because 'an account in no tier'
            "$Warnings" | Should -BeLike "*No account named 'AD-Missing'*"
        }

        It 'Writes each account in its own file of the folder of its tier, never a file of HGPM, and reads every tier it can' {
            $Directory.AuditTier = 'Tier1'
            Write-OADUCAuditEntry -Directory $Directory -Action 'SetUser' -Target 'CN=alice,OU=Users,DC=contoso,DC=com' -ObjectClass 'user' -ObjectName 'alice'
            $Other = [OADUCLdapDirectory]::new('contoso.com', 'DC=contoso,DC=com', 'dc1.contoso.com', 'Samba AD')
            $Other.Account = 'CONTOSO\tiers2'
            # The same domain read by another account: the same configuration.
            $script:OADUCConfigurationState.Directory = $Other
            $Other.AuditTier = 'Tier2'
            Write-OADUCAuditEntry -Directory $Other -Action 'SetComputer' -Target 'CN=PC1,OU=Workstations,DC=contoso,DC=com' -ObjectClass 'computer' -ObjectName 'PC1'

            $Month = [datetime]::UtcNow.ToString('yyyy-MM')
            $Computer = [Environment]::MachineName -replace '[^\w.-]', '_'
            @(Get-ChildItem -LiteralPath $script:Central -Recurse -File | ForEach-Object { $_.FullName.Substring($script:Central.Length + 1) -replace '\\', '/' } | Sort-Object) |
                Should -Be @("Tier1/contoso.com-$Month-CONTOSO_tiers1-$Computer-oaduc.jsonl", "Tier2/contoso.com-$Month-CONTOSO_tiers2-$Computer-oaduc.jsonl")
            $Entries = @(Get-OADUCAuditLog)
            @($Entries.Tier | Sort-Object) | Should -Be @('Tier1', 'Tier2')
            @(Get-OADUCAuditLog -Domain 'contoso.com').Count | Should -Be 2
        }

        It 'Appends to a share on Linux with the Python bindings of Samba, to a file of a new name when its file is not the account''s' -Skip:$IsWindows {
            $script:Calls = [System.Collections.Generic.List[object]]::new()
            Mock Get-Command { [pscustomobject]@{ Source = '/usr/bin/python3' } } -ParameterFilter { $Name -eq 'python3' }
            Mock Invoke-OADUCNativeCommand {
                $script:Calls.Add(@($ArgumentList))
                # The first file: made by someone else.
                [pscustomobject]@{ ExitCode = $(if ($script:Calls.Count -eq 1) { 3 } else { 0 }); Output = ''; Error = '' }
            }
            $Share = Get-OADUCAuditShare -Path '\\files\ad-audit\logs'
            $Warnings = @(Add-OADUCAuditLine -Folder '\\files\ad-audit\logs' -Name 'Tier1\contoso.com-2026-10-CONTOSO_tiers1-PC1.jsonl' -Line '{"Format":"x"}', '{"Format":"y"}' 3>&1)
            $script:Calls.Count | Should -Be 2
            $First = $script:Calls[0]
            $First[0] | Should -Be '-c'
            $First[1] | Should -BeLike '*conn.create_ex(path, DesiredAccess=0x1 | 0x4 | 0x80 | 0x20000 | 0x100000*' -Because 'open to append, not to write'
            @($First[2..4]) | Should -Be @('files', 'ad-audit', 'logs\Tier1\contoso.com-2026-10-CONTOSO_tiers1-PC1.jsonl')
            [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String($First[6])) | Should -Be '{"Format":"y"}' -Because 'every line in one call'
            $script:Calls[1][4] | Should -Match '^logs\\Tier1\\contoso\.com-2026-10-CONTOSO_tiers1-PC1-[0-9a-f]{8}\.jsonl$'
            "$Warnings" | Should -BeLike '*is not the account''s (someone else made it)*'
        }

        It 'Appends to a file of the same name someone else made, a file of a new name next to it (Windows)' -Skip:(-not $IsWindows) {
            Mock Add-OADUCAuditFileLine { if ($File -notmatch '-[0-9a-f]{8}\.jsonl$') { throw [System.UnauthorizedAccessException]::new('denied') }; $script:Target = $File }
            $Warnings = @(Add-OADUCAuditLine -Folder $script:Log -Name 'Tier1\contoso.com-2026-10-CONTOSO_tiers1-PC1.jsonl' -Line '{"Format":"x"}' 3>&1)
            $script:Target | Should -Match 'contoso\.com-2026-10-CONTOSO_tiers1-PC1-[0-9a-f]{8}\.jsonl$'
            "$Warnings" | Should -BeLike '*is not the account''s*'
        }
    }

    Describe 'Import of the log of a console into the central log' {
        It 'Puts each change in the file of its account, computer and month, in the folder of its tier, once' {
            $Old = Join-Path $TestDrive "old-$([guid]::NewGuid())"
            $Central = Join-Path $TestDrive "central-$([guid]::NewGuid())"
            $null = New-Item -ItemType Directory -Path $Old
            $Line = {
                param($Time, $Account, $Action)
                [ordered]@{ Format = 'OADUC.Audit/1'; Time = $Time; Domain = 'contoso.com'; Server = 'dc1.contoso.com'; Account = $Account; Computer = 'dc'; Action = $Action; Target = 'CN=alice,OU=Users'; ObjectClass = 'user'; ObjectName = 'alice'; Details = @{ Enabled = $true } } | ConvertTo-Json -Compress
            }
            Set-Content -LiteralPath (Join-Path $Old 'contoso.com-2026-10.jsonl') -Encoding utf8 -Value @(
                (& $Line '2026-10-11T10:00:00.0000000Z' 'CONTOSO\Administrator' 'NewUser')
                (& $Line '2026-10-12T10:00:00.0000000Z' 'CONTOSO\tiers1' 'SetUser')
                (& $Line '2026-10-13T10:00:00.0000000Z' 'local-user' 'SetUser')
            )
            Set-Content -LiteralPath (Join-Path $Old 'contoso.com-2026-09.jsonl') -Encoding utf8 -Value (& $Line '2026-09-30T10:00:00.0000000Z' 'CONTOSO\Administrator' 'NewUser')
            $Directory = [OADUCLdapDirectory]::new('contoso.com', 'DC=contoso,DC=com', 'dc1.contoso.com', 'Samba AD')
            Mock Use-OADUCDomainConfiguration { }
            Mock New-OADUCDirectoryConnection { [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru }
            Mock Get-OADUCAuditAccountTier { switch ($Account) { 'CONTOSO\Administrator' { 'Tier0' } 'CONTOSO\tiers1' { 'Tier1' } default { 'Unassigned' } } }

            $Result = @(Import-OADUCAuditLog -Path $Old -Destination $Central -Directory $Directory -Confirm:$false)
            @($Result.File | Sort-Object) | Should -Be @('Tier0\contoso.com-2026-09-CONTOSO_Administrator-dc-oaduc-imported.jsonl', 'Tier0\contoso.com-2026-10-CONTOSO_Administrator-dc-oaduc-imported.jsonl', 'Tier1\contoso.com-2026-10-CONTOSO_tiers1-dc-oaduc-imported.jsonl', 'Unassigned\contoso.com-2026-10-local-user-dc-oaduc-imported.jsonl') -Because 'the files the importer owns, apart from those the accounts write'
            $Entries = @(Get-OADUCAuditLog -Path $Central)
            $Entries.Count | Should -Be 4
            ($Entries | Where-Object Account -EQ 'CONTOSO\tiers1').Tier | Should -Be 'Tier1'
            # In UTC, as written: ConvertFrom-Json gives a date of the local time zone.
            $Time = ($Entries | Where-Object Account -EQ 'CONTOSO\tiers1').Time
            $Time.Kind | Should -Be 'Utc'
            $Time | Should -Be ([datetime]::new(2026, 10, 12, 10, 0, 0, [System.DateTimeKind]::Utc))
            ($Entries | Where-Object Account -EQ 'CONTOSO\tiers1').Details.Enabled | Should -BeTrue
            Test-Path -LiteralPath (Join-Path $Old 'contoso.com-2026-10.jsonl') | Should -BeTrue -Because 'kept without -Remove'

            # Again: nothing twice; -Remove deletes what was read.
            @(Import-OADUCAuditLog -Path $Old -Destination $Central -Directory $Directory -Remove -Confirm:$false) | Should -BeNullOrEmpty
            @(Get-OADUCAuditLog -Path $Central).Count | Should -Be 4
            @(Get-ChildItem -LiteralPath $Old -File) | Should -BeNullOrEmpty
        }
    }

    Describe 'Share of the central audit log' {
        It 'Gives each tier its folder: its groups create their files and read their tier, Tier 0 and the readers read everything' {
            $Folders = @(Get-OADUCAuditShareSddl -DomainAdminsSid 'S-1-5-21-1-2-3-512' -Tier0 'S-1-5-21-1-2-3-512', 'S-1-5-21-1-2-3-3000' -Tier1 'S-1-5-21-1-2-3-2001' -Tier2 'S-1-5-21-1-2-3-2002' -Readers 'S-1-5-21-1-2-3-4000')
            @($Folders.Folder) | Should -Be @('', 'Tier0', 'Tier1', 'Tier2', 'Unassigned', 'Archive')
            foreach ($Item in $Folders) {
                $Item.Sddl | Should -BeLike 'D:P(A;OICI;0x1f01ff;;;SY)(A;OICI;0x1f01ff;;;BA)(A;OICI;0x1f01ff;;;S-1-5-21-1-2-3-512)*' -Because 'protected, the administrators in full control'
                $Item.Sddl | Should -BeLike '*(A;OICI;0x1200a9;;;S-1-5-21-1-2-3-3000)*' -Because 'Tier 0 reads every folder'
                $Item.Sddl | Should -BeLike '*(A;OICI;0x1200a9;;;S-1-5-21-1-2-3-4000)*' -Because 'the readers too'
            }
            $Tier1 = $Folders | Where-Object Folder -EQ 'Tier1'
            $Tier1.Sddl | Should -BeLike '*(A;;0x1200ab;;;S-1-5-21-1-2-3-2001)(A;OIIO;0x1200a9;;;S-1-5-21-1-2-3-2001)*' -Because 'Tier 1 creates its files and reads those of its tier'
            $Tier1.Sddl | Should -Not -BeLike '*S-1-5-21-1-2-3-2002*' -Because 'Tier 2 has nothing in the folder of Tier 1'
            $Tier1.Sddl | Should -BeLike '*(A;OIIO;0x12019d;;;CO)(A;OIIO;0x12019d;;;S-1-3-4)' -Because 'the owner appends to its file, without writing over it, deleting it nor changing its permissions'
            ($Folders | Where-Object Folder -EQ 'Unassigned').Sddl | Should -BeLike '*(A;;0x1200ab;;;S-1-5-21-1-2-3-513)*' -Because 'the users of the domain, not the computers'
            $Root = ($Folders | Where-Object Folder -EQ '').Sddl
            $Root | Should -BeLike '*(A;;0x1200a9;;;S-1-5-21-1-2-3-2001)(A;;0x1200a9;;;S-1-5-21-1-2-3-2002)*' -Because 'the groups of the tiers list the share'
            $Root | Should -BeLike '*(A;;0x1000a0;;;AU)' -Because 'any other account only goes through it, to Unassigned'
            ($Folders | Where-Object Folder -EQ 'Archive').Sddl | Should -Not -BeLike '*0x1301bf*' -Because 'without purgers, only the administrators write the archives'

            # The purgers (Audit.Purgers): they read and delete everywhere, write the archives, and their own changes in Unassigned.
            $Purged = @(Get-OADUCAuditShareSddl -DomainAdminsSid 'S-1-5-21-1-2-3-512' -Tier1 'S-1-5-21-1-2-3-2001' -Purgers 'S-1-5-21-1-2-3-5000')
            foreach ($Item in $Purged | Where-Object Folder -NE 'Archive') { $Item.Sddl | Should -BeLike '*(A;OICI;0x1300e9;;;S-1-5-21-1-2-3-5000)*' -Because "the purgers read and delete in '$($Item.Folder)'" }
            ($Purged | Where-Object Folder -EQ 'Archive').Sddl | Should -BeLike '*(A;OICI;0x1301bf;;;S-1-5-21-1-2-3-5000)'
            ($Purged | Where-Object Folder -EQ 'Unassigned').Sddl | Should -BeLike '*(A;;0x1200ab;;;S-1-5-21-1-2-3-5000)*' -Because 'the retention writes its own change'
            ($Purged | Where-Object Folder -EQ 'Tier1').Sddl | Should -Not -BeLike '*(A;;0x1200ab;;;S-1-5-21-1-2-3-5000)*' -Because 'they write nothing in the folders of the tiers'

            # The readers of a tier (Audit.TierReaders): its folder only, without writing, and the share listed.
            $ByTier = @(Get-OADUCAuditShareSddl -DomainAdminsSid 'S-1-5-21-1-2-3-512' -Tier1 'S-1-5-21-1-2-3-2001' -Tier2 'S-1-5-21-1-2-3-2002' -Tier1Readers 'S-1-5-21-1-2-3-6001' -Tier2Readers 'S-1-5-21-1-2-3-6001', 'S-1-5-21-1-2-3-6002')
            ($ByTier | Where-Object Folder -EQ 'Tier1').Sddl | Should -BeLike '*(A;OICI;0x1200a9;;;S-1-5-21-1-2-3-6001)*' -Because 'a reader of Tier 1 reads its folder'
            ($ByTier | Where-Object Folder -EQ 'Tier2').Sddl | Should -BeLike '*(A;OICI;0x1200a9;;;S-1-5-21-1-2-3-6001)*(A;OICI;0x1200a9;;;S-1-5-21-1-2-3-6002)*'
            ($ByTier | Where-Object Folder -EQ 'Tier1').Sddl | Should -Not -BeLike '*S-1-5-21-1-2-3-6002*' -Because 'a reader of Tier 2 has nothing in the folder of Tier 1'
            foreach ($Folder in 'Tier0', 'Unassigned', 'Archive') { ($ByTier | Where-Object Folder -EQ $Folder).Sddl | Should -Not -BeLike '*S-1-5-21-1-2-3-600*' -Because "a reader of a tier reads nothing in '$Folder'" }
            @($ByTier.Sddl | Where-Object { $_ -like '*0x1200ab;;;S-1-5-21-1-2-3-600*' }) | Should -BeNullOrEmpty -Because 'it writes nowhere'
            ($ByTier | Where-Object Folder -EQ '').Sddl | Should -BeLike '*(A;;0x1200a9;;;S-1-5-21-1-2-3-6001)(A;;0x1200a9;;;S-1-5-21-1-2-3-6002)*' -Because 'it lists the share, not what it holds'

            # A role the configuration leaves empty (no readers, no Tier 2): no ACE without a SID.
            $Empty = @(Get-OADUCAuditShareSddl -DomainAdminsSid 'S-1-5-21-1-2-3-512' -Tier0 @($null) -Tier2 @($null) -Readers @($null) -Tier1Readers @($null))
            @($Empty.Sddl | Where-Object { $_ -like '*;;;)*' }) | Should -BeNullOrEmpty
        }

        It 'Writes the permissions of the folders on Windows' -Skip:(-not $IsWindows) {
            $Share = Join-Path $TestDrive 'share'
            # The account of the test as Domain Admins: it keeps its rights on the folders it makes.
            $Folders = @(Get-OADUCAuditShareSddl -DomainAdminsSid ([System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value) -Tier1 'S-1-5-21-1-2-3-2001')
            Set-OADUCAuditShareAcl -Path $Share -Folder $Folders -Confirm:$false
            $Acl = [System.IO.FileSystemAclExtensions]::GetAccessControl([System.IO.DirectoryInfo](Get-Item (Join-Path $Share 'Tier1')))
            $Acl.AreAccessRulesProtected | Should -BeTrue
            @($Acl.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]) | Where-Object { $_.IdentityReference.Value -eq 'S-1-5-21-1-2-3-2001' }).Count | Should -Be 2
        }

        It 'Adds its permissions to those of the folders already there, the share of HGPM: they stay, nothing is doubled (Windows)' -Skip:(-not $IsWindows) {
            $Share = Join-Path $TestDrive "share-$([guid]::NewGuid())"
            $Me = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
            # A folder of HGPM: its approvers write in Tier0.
            $Tier0 = New-Item -ItemType Directory -Path (Join-Path $Share 'Tier0') -Force
            $Hgpm = [System.Security.AccessControl.DirectorySecurity]::new()
            $Hgpm.SetSecurityDescriptorSddlForm("D:P(A;OICI;0x1f01ff;;;$Me)(A;;0x1200ab;;;S-1-5-21-1-2-3-3001)", [System.Security.AccessControl.AccessControlSections]::Access)
            [System.IO.FileSystemAclExtensions]::SetAccessControl([System.IO.DirectoryInfo]$Tier0, $Hgpm)
            $Folders = @(Get-OADUCAuditShareSddl -DomainAdminsSid $Me -Tier0 'S-1-5-21-1-2-3-2000')
            $Rules = {
                $Acl = [System.IO.FileSystemAclExtensions]::GetAccessControl([System.IO.DirectoryInfo](Get-Item (Join-Path $Share 'Tier0')))
                $Acl.AreAccessRulesProtected | Should -BeTrue
                @($Acl.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]))
            }
            Set-OADUCAuditShareAcl -Path $Share -Folder $Folders -Confirm:$false
            $First = & $Rules
            @($First | Where-Object { $_.IdentityReference.Value -eq 'S-1-5-21-1-2-3-3001' }).Count | Should -Be 1 -Because 'the approvers of HGPM keep their right'
            @($First | Where-Object { $_.IdentityReference.Value -eq 'S-1-5-21-1-2-3-2000' }).Count | Should -Be 2 -Because 'the writers of Tier 0 of OADUC are added'
            Set-OADUCAuditShareAcl -Path $Share -Folder $Folders -Confirm:$false
            @(& $Rules).Count | Should -Be $First.Count -Because 'written again, nothing is doubled'
        }

        It 'Adds its permissions to those of a folder of a share on Linux, with the Python bindings of Samba' -Skip:($IsWindows -or -not (Get-Command -Name 'python3' -CommandType Application -ErrorAction SilentlyContinue)) {
            # The function merge of the script that writes the permissions, run as it is.
            $Merge = [regex]::Match($script:OADUCAuditSharePython, '(?ms)^def merge\(.*?^    return result$').Value
            $Merge | Should -Not -BeNullOrEmpty
            $Test = @"
import sys
from samba.dcerpc import security
domain = security.dom_sid('S-1-5-32')
$Merge
hgpm = security.descriptor.from_sddl('D:P(A;OICI;0x1f01ff;;;SY)(A;;0x1200ab;;;S-1-5-21-1-2-3-3001)(A;OICIID;0x1200a9;;;S-1-5-21-1-2-3-9999)', domain)
given = security.descriptor.from_sddl('D:P(A;OICI;0x1f01ff;;;SY)(A;;0x1200ab;;;S-1-5-21-1-2-3-2000)', domain)
once = merge(hgpm, given)
twice = merge(once, given)
print(once.as_sddl(domain))
print(twice.as_sddl(domain))
print(merge(None, given).as_sddl(domain))
"@
            $Output = @(& python3 -c $Test 2>&1)
            if ($LASTEXITCODE -and "$Output" -match 'No module named .samba') { Set-ItResult -Skipped -Because 'the Samba Python bindings are not installed' ; return }
            $LASTEXITCODE | Should -Be 0 -Because "$Output"
            $Output[0] | Should -BeLike 'D:P*' -Because 'protected'
            $Output[0] | Should -BeLike '*S-1-5-21-1-2-3-3001*' -Because 'the entry of HGPM stays'
            $Output[0] | Should -BeLike '*S-1-5-21-1-2-3-2000*' -Because 'the entry of OADUC is added'
            $Output[0] | Should -Not -BeLike '*S-1-5-21-1-2-3-9999*' -Because 'an inherited entry is not kept in a protected DACL'
            ([regex]::Matches($Output[0], ';SY\)')).Count | Should -Be 1 -Because 'the same entry is not doubled'
            $Output[1] | Should -Be $Output[0] -Because 'written again, nothing changes'
            $Output[2] | Should -Not -BeLike '*3001*'
        }

        It 'Reads the groups of the roles in the domain, then prepares the share' {
            $script:Before = $script:OADUCConfigurationState.Override
            try {
                $script:OADUCConfigurationState.Override = @{ Audit = @{ Path = '\\files\ad-audit'; Tiers = @{ Tier1 = 'AD-Tier1-Admins'; Tier2 = '' }; Readers = 'AD-Auditors' } }
                $Directory = [OADUCLdapDirectory]::new('contoso.com', 'DC=contoso,DC=com', 'dc1.contoso.com', 'Samba AD')
                Mock Use-OADUCDomainConfiguration { }
                Mock New-OADUCDirectoryConnection { [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru }
                Mock Invoke-OADUCLdapBinarySearch { [pscustomobject]@{ Values = @{ objectSid = @(, [OADUCSecurityDescriptor]::ConvertSidToBytes('S-1-5-21-1-2-3')) } } }
                Mock Find-OADUCDomainAccount { foreach ($Item in $Name) { [pscustomobject]@{ Name = $Item; Sid = "S-1-5-21-1-2-3-$($Item.Length)" } } }
                Mock Set-OADUCAuditShareAcl { $script:Prepared = @{ Path = $Path; Folder = $Folder } }
                Mock Write-OADUCAuditEntry { }
                $Result = @(Initialize-OADUCAuditShare -Directory $Directory -Confirm:$false)
                $script:Prepared.Path | Should -Be '\\files\ad-audit'
                ($script:Prepared.Folder | Where-Object Folder -EQ 'Tier1').Sddl | Should -BeLike '*(A;;0x1200ab;;;S-1-5-21-1-2-3-15)*' -Because 'AD-Tier1-Admins'
                $Result.Count | Should -Be 6
                ($Result | Where-Object Path -EQ '\\files\ad-audit\Tier1').Writers | Should -Be @('AD-Tier1-Admins')
                ($Result | Where-Object Path -EQ '\\files\ad-audit\Tier2').Writers | Should -BeNullOrEmpty
                Should -Invoke Write-OADUCAuditEntry -Times 1 -Exactly -ParameterFilter { $Action -eq 'InitializeAuditShare' }
            } finally {
                $script:OADUCConfigurationState.Override = $script:Before
            }
        }
    }
}
