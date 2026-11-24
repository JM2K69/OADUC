#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# The well-known accounts (OADUCWellKnownSid): one table for the names shown and the names typed,
# in English and French; the accounts resolved by their name, *SID or SID, a well-known account of
# the domain by its RID when the domain names it in another language; the suggestions while typing
# and the completion of the parameters that take an account.
BeforeDiscovery {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

InModuleScope -ModuleName OADUC {
    BeforeAll {
        . (Join-Path $PSScriptRoot 'Fixtures' 'LdapDirectory.ps1')
        $DomainSid = 'S-1-5-21-1111-2222-3333'
    }

    Describe 'Table of the well-known accounts' {
        It 'Has each SID once, and each name once for its authority' {
            $All = [OADUCWellKnownSid]::All
            @($All.Sid | Select-Object -Unique).Count | Should -Be $All.Count
            @($All | ForEach-Object { "$($_.Authority)\$($_.Name)" } | Select-Object -Unique).Count | Should -Be $All.Count
            foreach ($Entry in $All) {
                $Entry.Sid | Should -Match '^(S-1-\d+(-\d+)+|-\d+)$'
                $Entry.FrenchName | Should -Not -BeNullOrEmpty
            }
        }

        It 'Has the accounts every domain has, Key Admins and the RODC groups included' {
            foreach ($Rid in '-498', '-500', '-512', '-513', '-515', '-516', '-518', '-519', '-520', '-521', '-522', '-525', '-526', '-527', '-553', '-571', '-572') {
                [OADUCWellKnownSid]::All.Sid | Should -Contain $Rid
            }
        }

        It 'Finds <Name> (domain accounts: <Domain>) as <Sid>' -ForEach @(
            @{ Name = 'Administrators'; Domain = $false; Sid = 'S-1-5-32-544' }
            @{ Name = 'BUILTIN\Administrateurs'; Domain = $false; Sid = 'S-1-5-32-544' }
            @{ Name = 'NT AUTHORITY\SYSTEM'; Domain = $false; Sid = 'S-1-5-18' }
            @{ Name = "AUTORITE NT\Syst`u{E8}me"; Domain = $false; Sid = 'S-1-5-18' }
            @{ Name = "utilisateurs authentifi`u{E9}s"; Domain = $false; Sid = 'S-1-5-11' }
            @{ Name = 'Tout le monde'; Domain = $false; Sid = 'S-1-1-0' }
            @{ Name = 'NT AUTHORITY\Users'; Domain = $false; Sid = $null }
            @{ Name = 'Domain Admins'; Domain = $false; Sid = $null }
            @{ Name = 'Domain Admins'; Domain = $true; Sid = '-512' }
            @{ Name = 'CONTOSO\Admins du domaine'; Domain = $true; Sid = '-512' }
            @{ Name = "Contr`u{F4}leurs de domaine"; Domain = $true; Sid = '-516' }
            @{ Name = 'Tier1-Admins'; Domain = $true; Sid = $null }
        ) {
            $Found = [OADUCWellKnownSid]::FindByName($Name, $Domain)
            if ($Sid) { $Found.Sid | Should -Be $Sid } else { $Found | Should -BeNullOrEmpty }
        }

        It 'Finds an account of a domain by its RID, and gives its SID in that domain' {
            $Found = [OADUCWellKnownSid]::FindBySid('*S-1-5-21-1111-2222-3333-519')
            $Found.Name | Should -Be 'Enterprise Admins'
            $Found.GetSid($DomainSid) | Should -Be "$DomainSid-519"
            $Found.GetSid($null) | Should -BeNullOrEmpty
            $Found.GetQualifiedName('CONTOSO') | Should -Be 'CONTOSO\Enterprise Admins'
            [OADUCWellKnownSid]::FindBySid('S-1-5-32-546').GetQualifiedName('CONTOSO') | Should -Be 'BUILTIN\Guests'
        }
    }

    Describe 'Accounts typed' {
        BeforeEach {
            $Directory = New-TestLdapDirectory
            Mock New-OADUCDirectoryConnection { [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru }
            # The domain names its groups in French: Domain Admins is not a sAMAccountName there. (The
            # SIDs written out: a mock does not see the variables of the tests.)
            Mock Invoke-OADUCLdapBinarySearch {
                if ($Scope -eq 'Base') { return [pscustomobject]@{ DistinguishedName = $SearchBase; Values = @{ objectSid = @(, [OADUCSecurityDescriptor]::ConvertSidToBytes('S-1-5-21-1111-2222-3333')) } } }
                if ($Filter -eq '(sAMAccountName=Tier1-Admins)') { return [pscustomobject]@{ DistinguishedName = 'CN=Tier1-Admins'; Values = @{ objectSid = @(, [OADUCSecurityDescriptor]::ConvertSidToBytes('S-1-5-21-1111-2222-3333-1105')) } } }
            }
        }

        It 'Resolves <Name> to <Sid>' -ForEach @(
            @{ Name = 'Authenticated Users'; Sid = 'S-1-5-11'; Resolved = 'Authenticated Users' }
            @{ Name = "Utilisateurs authentifi`u{E9}s"; Sid = 'S-1-5-11'; Resolved = 'Authenticated Users' }
            @{ Name = '*S-1-5-32-544'; Sid = 'S-1-5-32-544'; Resolved = 'S-1-5-32-544' }
            @{ Name = 'CONTOSO\Tier1-Admins'; Sid = 'S-1-5-21-1111-2222-3333-1105'; Resolved = 'Tier1-Admins' }
            @{ Name = 'Domain Admins'; Sid = 'S-1-5-21-1111-2222-3333-512'; Resolved = 'Domain Admins' }
            @{ Name = '*S-1-5-21-1111-2222-3333-1105'; Sid = 'S-1-5-21-1111-2222-3333-1105'; Resolved = 'S-1-5-21-1111-2222-3333-1105' }
        ) {
            $Account = @(Find-OADUCDomainAccount -Connection ([pscustomobject]@{}) -DomainDistinguishedName $Directory.Domain.DistinguishedName -Name $Name)[0]
            $Account.Sid | Should -Be $Sid
            $Account.Name | Should -Be $Resolved
        }

        It 'Still refuses an account that is neither in the domain nor well known' {
            { Find-OADUCDomainAccount -Connection ([pscustomobject]@{}) -DomainDistinguishedName $Directory.Domain.DistinguishedName -Name 'Nobody' } | Should -Throw "No account named 'Nobody' in the domain."
        }
    }
}
