#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# Rename, Move and Delete (OADUCObjectChange.ps1, the methods of the directory, Rename-, Move-,
# Remove-, Set-OADUCObject): in memory on the sample, the tree and the objects following; over LDAP
# mocked, the requests, the protection from accidental deletion and the audit log
# (OADUC.Ldap.tests.ps1 changes the test OU of a real domain controller).
BeforeDiscovery {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

InModuleScope -ModuleName OADUC {
    BeforeAll {
        $SamplePath = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'Samples' 'Directory.sample.json'
        $Domain = 'DC=corp,DC=contoso,DC=com'
        $Paris = "OU=Paris,OU=Sites,$Domain"
        # A connection that keeps what is sent to it in $script:Requests: the kind, the DN, the new
        # name and parent of a ModifyDN, the controls of a Delete.
        function New-TestConnection {
            [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru |
                Add-Member -MemberType ScriptMethod -Name SendRequest -Value {
                    param($Request)
                    $Kind = $Request.GetType().Name -replace 'Request$', ''
                    $script:Requests.Add([pscustomobject]@{
                            Kind = $Kind; DistinguishedName = $Request.DistinguishedName
                            NewName = $(if ($Kind -eq 'ModifyDN') { $Request.NewName }); NewParent = $(if ($Kind -eq 'ModifyDN') { $Request.NewParentDistinguishedName })
                            DeleteOldRdn = $(if ($Kind -eq 'ModifyDN') { $Request.DeleteOldRdn }); Controls = @($Request.Controls | ForEach-Object { $_.GetType().Name })
                        })
                    if ($script:Refuse.ContainsKey($Kind)) {
                        $Problem = [System.Exception]::new('Refused')
                        $Problem | Add-Member -NotePropertyName Response -NotePropertyValue ([pscustomobject]@{ ResultCode = $script:Refuse[$Kind]; ErrorMessage = $script:Refuse[$Kind] })
                        throw $Problem
                    }
                } -PassThru
        }
    }

    Describe 'Objects of a directory in memory' {
        BeforeEach { $Directory = Import-OADUCDirectory -Path $SamplePath }

        It 'Finds an object by its DN, a container of the tree, or an object by its account name or name' {
            $Directory.FindObject("OU=Groups,$Paris") | Should -BeOfType ([OADUCContainer])
            $Directory.FindObject("CN=Paris - All,OU=Groups,$Paris") | Should -BeOfType ([OADUCGroup])
            $Directory.FindObject('GL-Paris-Share-RW').DistinguishedName | Should -Be "CN=GL-Paris-Share-RW,OU=Groups,$Paris"
            $Directory.FindObject('CORP\amartin').Name | Should -Be 'Alice Martin'
            $Directory.FindObject('PAR-WS-001').SamAccountName | Should -Be 'PAR-WS-001$'
            $Directory.FindObject('Paul Lambert (supplier)') | Should -BeOfType ([OADUCContact])
            { $Directory.FindObject('nothing') } | Should -Throw "*No object 'nothing' in corp.contoso.com*"
            { $Directory.FindObject('') } | Should -Throw '*object is required*'
        }

        It 'Renames an object: its DN, and the groups of the objects follow a group' {
            $Group = $Directory.FindObject('GL-Paris-Share-RW')
            $Renamed = $Directory.RenameObject($Group, 'GL-Paris-Share-RO')
            $Renamed.Name | Should -Be 'GL-Paris-Share-RO'
            $Renamed.DistinguishedName | Should -Be "CN=GL-Paris-Share-RO,OU=Groups,$Paris"
            $Directory.FindAccount('amartin').MemberOf | Should -Contain "CN=GL-Paris-Share-RO,OU=Groups,$Paris"
            $Directory.FindAccount('amartin').MemberOf | Should -Not -Contain "CN=GL-Paris-Share-RW,OU=Groups,$Paris"
            $Group.SamAccountName | Should -Be 'GL-Paris-Share-RW' -Because 'its account name stays'
            { $Directory.RenameObject($Group, 'Paris - All') } | Should -Throw "*An object named 'Paris - All' already exists*"
            { $Directory.RenameObject($Group, ' ') } | Should -Throw '*new name is required*'
        }

        It 'Renames a container: its DN, those of the containers and objects below it, the tree by name' {
            $Unit = $Directory.FindObject($Paris)
            $null = $Directory.RenameObject($Unit, 'Lutece')
            $Unit.DistinguishedName | Should -Be "OU=Lutece,OU=Sites,$Domain"
            $Directory.FindContainer("OU=Users,OU=Lutece,OU=Sites,$Domain") | Should -Not -BeNullOrEmpty
            $Directory.FindContainer("OU=Users,$Paris") | Should -BeNullOrEmpty
            @($Directory.GetObjects("OU=Users,OU=Lutece,OU=Sites,$Domain", $false).Name) | Should -Contain 'Alice Martin'
            $Directory.FindAccount('amartin').DistinguishedName | Should -Be "CN=Alice Martin,OU=Users,OU=Lutece,OU=Sites,$Domain"
            $Directory.FindAccount('amartin').MemberOf | Should -Be @("CN=GL-Paris-Share-RW,OU=Groups,OU=Lutece,OU=Sites,$Domain")
            @($Directory.FindContainer("OU=Sites,$Domain").Children.Name) | Should -Be @('Lutece', 'Lyon')
            { $Directory.RenameObject($Directory.Domain, 'x') } | Should -Throw '*domain is not renamed*'
        }

        It 'Moves an object and a container, not a container below itself' {
            $Alice = $Directory.MoveObject($Directory.FindAccount('amartin'), "OU=Disabled Objects,$Domain")
            $Alice.DistinguishedName | Should -Be "CN=Alice Martin,OU=Disabled Objects,$Domain"
            @($Directory.GetObjects("OU=Users,$Paris", $false).Name) | Should -Not -Contain 'Alice Martin'
            @($Directory.GetObjects("OU=Disabled Objects,$Domain", $false).Name) | Should -Contain 'Alice Martin'
            $Workstations = $Directory.MoveObject($Directory.FindObject("OU=Workstations,$Paris"), "OU=Servers,$Domain")
            $Workstations.Parent.Name | Should -Be 'Servers'
            @($Directory.GetObjects("OU=Workstations,OU=Servers,$Domain", $false).Name) | Should -Contain 'PAR-WS-001'
            { $Directory.MoveObject($Directory.FindObject("OU=Groups,$Paris"), "OU=Lyon,OU=Sites,$Domain") } | Should -Throw "*An object named 'Groups' already exists in OU=Lyon*"
            { $Directory.MoveObject($Directory.FindObject("OU=Sites,$Domain"), "OU=Lyon,OU=Sites,$Domain") } | Should -Throw '*cannot be moved to itself, nor below itself*'
            { $Directory.MoveObject($Alice, "OU=Nowhere,$Domain") } | Should -Throw '*is not in the tree*'
            $Same = $Directory.MoveObject($Alice, "OU=Disabled Objects,$Domain")
            $Same.DistinguishedName | Should -Be "CN=Alice Martin,OU=Disabled Objects,$Domain" -Because 'already there: nothing changes'
        }

        It 'Deletes an object, the groups of the objects without it' {
            $Group = $Directory.FindObject('GL-Paris-Share-RW')
            $Directory.RemoveObject($Group, $false)
            { $Directory.FindObject('GL-Paris-Share-RW') } | Should -Throw '*No object*'
            $Directory.FindAccount('amartin').MemberOf | Should -BeNullOrEmpty
        }

        It 'Deletes a container with what it holds only when asked, and nothing protected from accidental deletion' {
            $Users = $Directory.FindObject("OU=Users,$Paris")
            { $Directory.RemoveObject($Users, $false) } | Should -Throw '*Users contains other objects*-Recursive*'
            $Directory.RemoveObject($Users, $true)
            $Directory.FindContainer("OU=Users,$Paris") | Should -BeNullOrEmpty
            { $Directory.FindAccount('amartin') } | Should -Throw '*No user or computer*'
            $Unit = $Directory.NewOrganizationalUnit($Paris, 'Kept', '', $true)
            $Directory.TestDeletionProtection($Unit) | Should -BeTrue
            { $Directory.RemoveObject($Unit, $false) } | Should -Throw '*Kept is protected from accidental deletion*'
            { $Directory.RemoveObject($Directory.FindObject($Paris), $true) } | Should -Throw '*Paris holds Kept, protected from accidental deletion*'
            $Directory.SetDeletionProtection($Unit, $false)
            $Directory.TestDeletionProtection($Unit) | Should -BeFalse
            $Directory.RemoveObject($Unit, $false)
            $Directory.FindContainer("OU=Kept,$Paris") | Should -BeNullOrEmpty
            { $Directory.RemoveObject($Directory.Domain, $true) } | Should -Throw '*domain is not deleted*'
        }

        It 'Changes nothing in a directory read only' {
            $Directory.IsReadOnly = $true
            { $Directory.RenameObject($Directory.FindAccount('amartin'), 'X') } | Should -Throw '*read only*'
            { $Directory.RemoveObject($Directory.FindAccount('amartin'), $false) } | Should -Throw '*read only*'
            $Directory.FindAccount('amartin').Name | Should -Be 'Alice Martin'
        }
    }

    Describe 'Objects over LDAP' {
        BeforeEach {
            $Ldap = [OADUCLdapDirectory]::new('corp.contoso.com', $Domain, 'dc1.corp.contoso.com', 'Samba AD')
            $Sites = $Ldap.AddOrganizationalUnit($Ldap.Domain, 'Sites')
            $null = $Ldap.AddOrganizationalUnit($Sites, 'Paris')
            $null = $Ldap.AddOrganizationalUnit($Sites, 'Lyon')
            $script:Requests = [System.Collections.Generic.List[object]]::new()
            $script:Refuse = @{}
            $script:Protected = $false
            $Alice = [OADUCUser]@{ Name = 'Alice Martin'; ObjectClass = 'user'; SamAccountName = 'amartin'; DistinguishedName = "CN=Alice Martin,$Paris" }
            Mock New-OADUCDirectoryConnection { New-TestConnection }
            Mock Get-OADUCDomainSecurityDescriptor { [pscustomobject]@{ Dacl = @() } }
            Mock Test-OADUCDeletionProtection { $script:Protected }
            Mock Invoke-OADUCLdapSearch { }
            Mock Write-OADUCAuditEntry { }
            Mock Write-OADUCLogEntry { }
        }

        It 'Renames with a ModifyDN of its RDN, and says it in the audit log' {
            $null = $Ldap.RenameObject($Alice, 'Alice Dupont')
            $script:Requests[0].Kind | Should -Be 'ModifyDN'
            $script:Requests[0].DistinguishedName | Should -Be "CN=Alice Martin,$Paris"
            $script:Requests[0].NewName | Should -Be 'CN=Alice Dupont'
            $script:Requests[0].NewParent | Should -Be $Paris
            $script:Requests[0].DeleteOldRdn | Should -BeTrue
            $Alice.DistinguishedName | Should -Be "CN=Alice Dupont,$Paris"
            Should -Invoke Write-OADUCAuditEntry -Times 1 -Exactly -ParameterFilter { $Action -eq 'RenameObject' -and $Details.From -eq "CN=Alice Martin,$Paris" -and $Details.To -eq "CN=Alice Dupont,$Paris" }
        }

        It 'Moves a container of the tree: the request, the tree' {
            $Unit = $Ldap.FindContainer($Paris)
            $null = $Ldap.MoveObject($Unit, "OU=Lyon,OU=Sites,$Domain")
            $script:Requests[0].NewName | Should -Be 'OU=Paris'
            $script:Requests[0].NewParent | Should -Be "OU=Lyon,OU=Sites,$Domain"
            $Ldap.FindContainer("OU=Paris,OU=Lyon,OU=Sites,$Domain") | Should -Be $Unit
            Should -Invoke Write-OADUCAuditEntry -Times 1 -Exactly -ParameterFilter { $Action -eq 'MoveObject' -and $ObjectClass -eq 'organizationalUnit' }
        }

        It 'Says when an object of the name is there' {
            $script:Refuse = @{ ModifyDN = 'EntryAlreadyExists' }
            { $Ldap.RenameObject($Alice, 'Bob Durand') } | Should -Throw "*An object named 'Bob Durand' already exists in $Paris*"
            $Alice.DistinguishedName | Should -Be "CN=Alice Martin,$Paris" -Because 'nothing changed'
            Should -Invoke Write-OADUCAuditEntry -Times 0 -Exactly
        }

        It 'Deletes an object; a container with what it holds with the tree delete control' {
            $Ldap.RemoveObject($Alice, $false)
            $script:Requests[0].Kind | Should -Be 'Delete'
            $script:Requests[0].Controls | Should -BeNullOrEmpty
            Should -Invoke Write-OADUCAuditEntry -Times 1 -Exactly -ParameterFilter { $Action -eq 'RemoveObject' -and $Target -eq "CN=Alice Martin,$Paris" -and -not $Details.Recursive }
            Mock Invoke-OADUCLdapSearch { [pscustomobject]@{ DistinguishedName = "CN=x,$SearchBase"; Attributes = @{} } } -ParameterFilter { $Scope -eq 'OneLevel' }
            $Unit = $Ldap.FindContainer($Paris)
            { $Ldap.RemoveObject($Unit, $false) } | Should -Throw '*Paris contains other objects*'
            $Ldap.RemoveObject($Unit, $true)
            $script:Requests[-1].Controls | Should -Be @('TreeDeleteControl')
            $Ldap.FindContainer($Paris) | Should -BeNullOrEmpty -Because 'out of the tree'
        }

        It 'Refuses to delete an object protected from accidental deletion, before any request' {
            $script:Protected = $true
            { $Ldap.RemoveObject($Alice, $false) } | Should -Throw '*Alice Martin is protected from accidental deletion: clear its protection first*'
            $script:Requests.Count | Should -Be 0
        }

        It 'Protects an object, or no longer, and says it in the audit log' {
            Mock Set-OADUCDomainDeletionProtection { }
            $Unit = $Ldap.FindContainer($Paris)
            $Ldap.SetDeletionProtection($Unit, $false)
            Should -Invoke Set-OADUCDomainDeletionProtection -Times 1 -Exactly -ParameterFilter { $DistinguishedName -eq $Paris -and -not $Protected }
            Should -Invoke Write-OADUCAuditEntry -Times 1 -Exactly -ParameterFilter { $Action -eq 'SetDeletionProtection' -and -not $Details.ProtectedFromAccidentalDeletion }
            $script:Protected = $true
            $Ldap.TestDeletionProtection($Unit) | Should -BeTrue
        }

        It 'Asks the add-ons before any change' {
            Mock Invoke-OADUCAddOnBeforeChange { throw 'Contoso: a ticket is required.' }
            { $Ldap.RenameObject($Alice, 'X') } | Should -Throw '*a ticket is required*'
            { $Ldap.RemoveObject($Alice, $false) } | Should -Throw '*a ticket is required*'
            $script:Requests.Count | Should -Be 0
        }
    }

    Describe 'Commands' {
        BeforeEach { $Directory = Import-OADUCDirectory -Path $SamplePath }

        It 'Renames, moves, protects and deletes, -WhatIf changing nothing' {
            Rename-OADUCObject -Directory $Directory -Identity 'GL-Paris-Share-RW' -NewName 'GL-Paris-Share-RO' -WhatIf
            $Directory.FindObject('GL-Paris-Share-RW').Name | Should -Be 'GL-Paris-Share-RW'
            (Rename-OADUCObject -Directory $Directory -Identity 'GL-Paris-Share-RW' -NewName 'GL-Paris-Share-RO' -PassThru).Name | Should -Be 'GL-Paris-Share-RO'
            Get-OADUCObject -Directory $Directory -Container "OU=Users,$Paris" -Type User | Move-OADUCObject -Directory $Directory -TargetPath "OU=Disabled Objects,$Domain"
            @(Get-OADUCObject -Directory $Directory -Container "OU=Users,$Paris" -Type User) | Should -BeNullOrEmpty
            $Unit = New-OADUCOrganizationalUnit -Directory $Directory -Path $Paris -Name 'Kept'
            Remove-OADUCObject -Directory $Directory -Identity $Unit.DistinguishedName -Confirm:$false -ErrorVariable Problem -ErrorAction SilentlyContinue
            "$Problem" | Should -BeLike '*protected from accidental deletion*'
            Set-OADUCObject -Directory $Directory -Identity $Unit.DistinguishedName -ProtectedFromAccidentalDeletion $false
            Remove-OADUCObject -Directory $Directory -Identity $Unit.DistinguishedName -WhatIf
            $Directory.FindContainer($Unit.DistinguishedName) | Should -Not -BeNullOrEmpty
            Remove-OADUCObject -Directory $Directory -Identity $Unit.DistinguishedName -Confirm:$false
            $Directory.FindContainer($Unit.DistinguishedName) | Should -BeNullOrEmpty
            Remove-OADUCObject -Directory $Directory -Identity "OU=Groups,$Paris" -Recursive -Confirm:$false
            $Directory.FindContainer("OU=Groups,$Paris") | Should -BeNullOrEmpty
            Move-OADUCObject -Directory $Directory -Identity nobody -TargetPath $Paris -ErrorVariable Missing -ErrorAction SilentlyContinue
            "$Missing" | Should -BeLike "*No object 'nobody'*"
        }
    }
}
