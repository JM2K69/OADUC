#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# The status bar of the consoles (Get-OADUCStatusBarItem, Get-OADUCVersionStatusItem): this
# computer, its addresses, its domain, the domain controller and the account the directory was
# read with, and the version of OADUC with its dot. The items are classes of the module: no
# Avalonia here.
BeforeDiscovery {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

InModuleScope -ModuleName OADUC {
    BeforeAll {
        $SambaDc = [OADUCPlatform]@{
            ComputerName = 'dc'; OperatingSystem = 'Linux'; OperatingSystemDescription = 'Debian GNU/Linux 13 (trixie)'
            IPAddresses = @('10.0.0.51', '2001:db8::51'); DomainName = 'hardenbox.labo'; IsDomainController = $true; DomainControllerType = 'Samba'
        }
        $Workstation = [OADUCPlatform]@{ ComputerName = 'pc'; OperatingSystem = 'Windows'; OperatingSystemDescription = 'Microsoft Windows 10.0.26300' }
        function New-TestLdapDirectory {
            $Directory = [OADUCLdapDirectory]::new('hardenbox.labo', 'DC=hardenbox,DC=labo', 'dc.hardenbox.labo', 'Samba AD')
            $Directory.Account = 'HARDENBOX\Administrator'
            $Directory
        }
    }

    Describe 'Status bar' {
        AfterEach { $null = Set-OADUCLanguage -Language 'en-US' }

        It 'Shows a Samba domain controller reading its own domain, and the account' {
            $Items = @(Get-OADUCStatusBarItem -Platform $SambaDc -Directory (New-TestLdapDirectory))
            @($Items.Text) | Should -Be @(
                'dc - Debian GNU/Linux 13 (trixie) (Samba domain controller)'
                'IP 10.0.0.51, 2001:db8::51'
                'Domain hardenbox.labo'
                'DC dc.hardenbox.labo (Samba AD)'
                'Connected as HARDENBOX\Administrator')
            $Items[0].ToolTip | Should -Be 'This computer: dc (Linux, Samba domain controller of hardenbox.labo)'
            $Items[3].ToolTip | Should -Be 'Directory read over LDAP from dc.hardenbox.labo (Samba AD)'
            $Items[4].ToolTip | Should -Be 'The directory is read as HARDENBOX\Administrator, an administrator of the domain.'
            $Items | ForEach-Object { $_.IconData | Should -Match '^F1 M' }
            @($Items | Where-Object HasBadge) | Should -BeNullOrEmpty -Because 'only the version has a dot'
        }

        It 'Says what the account can change: <Case>' -ForEach @(
            @{ Case = 'an administrator of the domain'; ReadOnly = $false; Administrator = $true; Text = 'Connected as HARDENBOX\Administrator'; Tip = '*, an administrator of the domain.' }
            @{ Case = 'a delegated account'; ReadOnly = $false; Administrator = $false; Text = 'Connected as HARDENBOX\Administrator'; Tip = '*: it changes what its rights in the domain allow.' }
            @{ Case = 'a directory read only'; ReadOnly = $true; Administrator = $true; Text = 'Connected as HARDENBOX\Administrator (read only)'; Tip = '*: nothing can be changed.' }
        ) {
            $Directory = New-TestLdapDirectory
            $Directory.IsReadOnly = $ReadOnly
            $Directory.IsDomainAdministrator = $Administrator
            $Item = @(Get-OADUCStatusBarItem -Platform $SambaDc -Directory $Directory)[4]
            $Item.Text | Should -Be $Text
            $Item.ToolTip | Should -BeLike $Tip
        }

        It 'Shows <Case>' -ForEach @(
            @{ Case = 'the demonstration directory'; Demo = $true; Error = $null; Expected = 'No domain controller: demonstration directory' }
            @{ Case = 'an offline directory'; Demo = $false; Error = $null; Expected = 'No domain controller: corp.contoso.com offline' }
            @{ Case = 'a domain that could not be read'; Demo = $null; Error = 'LDAP connection failed'; Expected = 'Domain controller not reached' }
            @{ Case = 'no directory'; Demo = $null; Error = $null; Expected = 'No directory read' }
        ) {
            $Directory = if ($null -ne $Demo) { Import-OADUCDirectory -Path (Join-Path $PSScriptRoot '..' '..' 'OADUC' 'Samples' 'Directory.sample.json') }
            if ($Demo) { $Directory.IsDemonstration = $true }
            $Items = @(Get-OADUCStatusBarItem -Platform $Workstation -Directory $Directory -DirectoryError $Error)
            $Items.Count | Should -Be 4 -Because 'no account without a domain controller'
            $Items[3].Text | Should -Be $Expected
            if ($Error) { $Items[3].ToolTip | Should -Be $Error }
        }

        It 'Shows a computer outside a domain without network address' {
            $Items = @(Get-OADUCStatusBarItem -Platform $Workstation)
            @($Items.Text) | Should -Be @('pc - Microsoft Windows 10.0.26300', 'No network address', 'Not in a domain', 'No directory read')
        }

        It 'Speaks French' {
            $null = Set-OADUCLanguage -Language 'fr-FR'
            $Items = @(Get-OADUCStatusBarItem -Platform $SambaDc -Directory (New-TestLdapDirectory))
            $Items[0].Text | Should -Be ('dc - Debian GNU/Linux 13 (trixie) (contr' + [char]0xF4 + 'leur de domaine Samba)')
            $Items[2].Text | Should -Be 'Domaine hardenbox.labo'
            $Items[4].Text | Should -Be ('Connect' + [char]0xE9 + ' en tant que HARDENBOX\Administrator')
        }
    }

    Describe 'Version of OADUC in the status bar' {
        BeforeEach {
            $script:Latest = [semver]'0.1.6-alpha'
            Mock Get-OADUCModuleVersion { [pscustomobject]@{ Version = [semver]'0.1.5-alpha'; Path = 'C:\Users\me\Documents\PowerShell\Modules\OADUC\0.1.5' } }
            Mock Get-OADUCEditionVersion { '0.1.5-alpha' }
            Mock Get-OADUCPackageAddOn { }
            Mock Get-OADUCLatestGalleryVersion { $script:Latest }
            Mock Get-InstalledPSResource { [pscustomobject]@{ Name = 'OADUC'; InstalledLocation = 'C:\Users\me\Documents\PowerShell\Modules' } }
            Mock Test-OADUCUpdateCheckSkipped { $false }
        }

        It 'Shows a newer version with an orange dot, its command in the tooltip' {
            $Item = Get-OADUCVersionStatusItem
            $Item | Should -BeOfType [AvaloniaStatusItem]
            $Item.Text | Should -Be 'OADUC 0.1.5-alpha: 0.1.6-alpha available'
            $Item.ToolTip | Should -BeLike '*Update-PSResource -Name OADUC -Prerelease*'
            $Item.HasBadge | Should -BeTrue
            $Item.BadgeBrush | Should -Be '#CA5010'
        }

        It 'Shows the latest version with a green dot, and grey when the Gallery is not read' {
            $script:Latest = [semver]'0.1.5-alpha'
            $Item = Get-OADUCVersionStatusItem
            $Item.Text | Should -Be 'OADUC 0.1.5-alpha'
            $Item.BadgeBrush | Should -Be '#107C10'
            $script:Latest = $null
            (Get-OADUCVersionStatusItem).BadgeBrush | Should -Be '#8A8886'
            Mock Test-OADUCUpdateCheckSkipped { $true }
            $script:Latest = [semver]'0.1.6-alpha'
            (Get-OADUCVersionStatusItem).BadgeBrush | Should -Be '#8A8886'
            Should -Invoke Get-OADUCLatestGalleryVersion -Times 2 -Exactly -Because 'the Gallery is not read when the check is off'
        }
    }
}
