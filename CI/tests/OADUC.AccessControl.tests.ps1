#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# Security descriptors ([MS-DTYP] 2.4.6, OADUCSecurityDescriptor): read, written back, as SDDL,
# the SIDs as bytes. The fixture is the security descriptor of an object of a Samba 4.22 domain
# (its Default Domain Policy), as read over LDAP (owner, group, DACL).
BeforeDiscovery {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

InModuleScope -ModuleName OADUC {
    BeforeAll {
        $DefaultDomainPolicy = [Convert]::FromHexString(
            '010004901400000030000000000000004C000000010500000000000515000000CAFBEA053FAB93C54282BD9F00020000010500000000000515000000CAFBEA05' +
            '3FAB93C54282BD9F000200000400EC000800000000022400FF000F00010500000000000515000000CAFBEA053FAB93C54282BD9F0002000000022400FF000F' +
            '00010500000000000515000000CAFBEA053FAB93C54282BD9F07020000000A1400FF000F0001010000000000030000000000002400FF000F000105000000000005' +
            '15000000CAFBEA053FAB93C54282BD9F0002000000021400FF000F00010100000000000512000000000214009400020001010000000000050B00000005022800' +
            '00010000010000008FFDACEDB3FFD111B41D00A0C968F93901010000000000050B0000000002140094000200010100000000000509000000')
        $Domain = 'S-1-5-21-99285962-3314789183-2679996994'
        $Apply = 'edacfd8f-ffb3-11d1-b41d-00a0c968f939'
    }

    Describe 'Security descriptors' {
        It 'Reads a security descriptor read over LDAP and writes it back byte for byte' {
            $Descriptor = [OADUCSecurityDescriptor]::Parse($DefaultDomainPolicy)
            $Descriptor.Owner | Should -Be "$Domain-512"
            $Descriptor.Group | Should -Be "$Domain-512"
            $Descriptor.Dacl.Count | Should -Be 8
            [Convert]::ToHexString($Descriptor.ToBytes()) | Should -Be ([Convert]::ToHexString($DefaultDomainPolicy))
        }

        It 'Gives the SDDL of the descriptor with SIDs and hexadecimal rights' {
            ([OADUCSecurityDescriptor]::Parse($DefaultDomainPolicy)).ToSddl() | Should -Be (
                "O:$Domain-512G:$Domain-512D:P(A;CI;0x000f00ff;;;$Domain-512)(A;CI;0x000f00ff;;;$Domain-519)(A;CIIO;0x000f00ff;;;S-1-3-0)" +
                "(A;;0x000f00ff;;;$Domain-512)(A;CI;0x000f00ff;;;S-1-5-18)(A;CI;0x00020094;;;S-1-5-11)" +
                "(OA;CI;0x00000100;$Apply;;S-1-5-11)(A;CI;0x00020094;;;S-1-5-9)")
        }

        It 'Converts SIDs to bytes and back' {
            foreach ($Sid in 'S-1-5-11', 'S-1-3-0', 'S-1-5-32-554', "$Domain-1104", 'S-1-16-12288') {
                $Bytes = [OADUCSecurityDescriptor]::ConvertSidToBytes($Sid)
                [OADUCSecurityDescriptor]::ConvertSidToString($Bytes, 0) | Should -Be $Sid
            }
            { [OADUCSecurityDescriptor]::ConvertSidToBytes('Domain Admins') } | Should -Throw -ExpectedMessage '*Not a SID*'
        }

        It 'Keeps the entries it does not edit byte for byte' {
            $Descriptor = [OADUCSecurityDescriptor]::Parse($DefaultDomainPolicy)
            # An audit ACE (type 2) in the DACL position, as a callback ACE would be.
            $Raw = [byte[]]@(2, 0x40, 20, 0, 0xFF, 0x01, 0x1F, 0) + [OADUCSecurityDescriptor]::ConvertSidToBytes('S-1-1-0')
            $Descriptor.Dacl.Add([OADUCAce]::Parse($Raw, 0))
            $Again = [OADUCSecurityDescriptor]::Parse($Descriptor.ToBytes())
            $Again.Dacl.Count | Should -Be 9
            [Convert]::ToHexString($Again.Dacl[8].ToBytes()) | Should -Be ([Convert]::ToHexString($Raw))
        }
    }
}
