# Commands

Each command has its page, its help with its parameters and examples: click its name.
`Get-Help <command> -Full` gives the same help in PowerShell, and `Get-Help <command> -Online` opens its
page. The commands that write (the objects and the password policies of the domain, the
configuration of the domain, the share and the files of the audit log, the event source) support
`-WhatIf` and `-Confirm`.

## The domain

| Command | Does |
|---|---|
| [`Get-OADUCDirectory`](commands/get-oaducdirectory.md) `[-Server] [-Credential] [-UseSsl] [-Port]` | reads the domain over LDAP, as Active Directory Users and Computers shows it: its organizational units, its containers and its builtin domain, the rights of the account, and the configuration of the domain |
| [`Import-OADUCDirectory`](commands/import-oaducdirectory.md) `-Path` | reads a domain from a JSON description (offline, demonstrations, tests) |
| [`Show-OADUCUsersAndComputers`](commands/show-oaducusersandcomputers.md) `[-Server] [-Credential] [-UseSsl] [-Directory] [-Language]` | opens the console of the users and computers, as Active Directory Users and Computers: the tree of the domain, the containers and objects of the selected container, Advanced Features, Refresh |
| [`Get-OADUCObject`](commands/get-oaducobject.md) `[-Container] [-Type] [-Advanced] [-Directory] [-Server] [-Credential] [-UseSsl]` | gives the objects of a container, as the list of Active Directory Users and Computers: its users, groups, computers, contacts and other objects, one level, read when the command runs |
| [`Find-OADUCObject`](commands/find-oaducobject.md) `[[-Name]] [-SearchBase] [-Type] [-Advanced] [-First] [-Directory] [-Server] [-Credential] [-UseSsl]` | finds the users, groups, computers and contacts of a container and below it whose name begins with the text, as Find of Active Directory Users and Computers (ambiguous name resolution), the first 1000 by default |
| [`Get-OADUCObjectProperty`](commands/get-oaducobjectproperty.md) `[-DistinguishedName] [-Advanced] [-Directory] [-Server] [-Credential] [-UseSsl]` | gives the properties of an object, as its property pages in Active Directory Users and Computers: General, Account, Member Of, Members, Object... for its kind, and with `-Advanced` every attribute |

Without `-Server`, the domain is read from its PDC emulator, where the configuration of the domain
is written. On Linux, get a Kerberos ticket first (`kinit`).

```powershell
$Directory = Get-OADUCDirectory -Server dc.hardenbox.labo
$Directory.Domain.Children | Format-Table Name, Kind, DistinguishedName
Get-OADUCObject -Directory $Directory -Container "CN=Users,$($Directory.Domain.DistinguishedName)"
$Directory.GetContainers() | Get-OADUCObject -Directory $Directory -Type Computer | Format-Table Name, OperatingSystem, IsDisabled
```

## New objects

The objects New of Active Directory Users and Computers makes, in a container (`-Path`, its
distinguished name), written to the domain controller the domain is read from, then to the audit
log; an add-on may refuse them. A name already there, an account name already used, a character an
account name cannot hold are refused before anything is written.

| Command | Does |
|---|---|
| [`New-OADUCUser`](commands/new-oaducuser.md) `-Name -Path [-GivenName] [-Surname] [-DisplayName] [-SamAccountName] [-UserPrincipalName] [-AccountPassword \| -GeneratePassword [-Kind]] [-ChangePasswordAtLogon] [-PasswordNeverExpires] [-Disabled]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | makes a user: its logon names made from its names by default, its password typed or generated (given once), enabled when it has one; a password the policy refuses leaves nothing |
| [`New-OADUCGroup`](commands/new-oaducgroup.md) `-Name -Path [-SamAccountName] [-GroupScope] [-GroupCategory]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | makes a group: Global and Security by default |
| [`New-OADUCComputer`](commands/new-oaduccomputer.md) `-Name -Path [-SamAccountName]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | makes the account of a computer before it joins the domain |
| [`New-OADUCContact`](commands/new-oaduccontact.md) `-Name -Path [-GivenName] [-Surname] [-DisplayName] [-EmailAddress]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | makes a contact: a person with no account |
| [`New-OADUCOrganizationalUnit`](commands/new-oaducorganizationalunit.md) `-Name -Path [-Description] [-ProtectedFromAccidentalDeletion]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | makes an organizational unit, protected from accidental deletion by default |

```powershell
$users = "OU=Users,OU=Paris,$($Directory.Domain.DistinguishedName)"
New-OADUCUser -Directory $Directory -Path $users -Name 'Zoe Martin' -GivenName Zoe -Surname Martin -SamAccountName zmartin -GeneratePassword -ChangePasswordAtLogon
New-OADUCGroup -Directory $Directory -Path $users -Name 'GL-Paris-Print' -GroupScope DomainLocal
```

## Rename, move, delete

Rename, Move and Delete of Active Directory Users and Computers, for an object or a container
(`-Identity`: a distinguished name, an account name or a name, or the objects piped), written to the
domain controller the domain is read from, then to the audit log; an add-on may refuse them. The
domain controller keeps the links: the groups follow an object renamed or moved.

| Command | Does |
|---|---|
| [`Rename-OADUCObject`](commands/rename-oaducobject.md) `-Identity -NewName [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | renames an object or a container (its CN or OU) |
| [`Move-OADUCObject`](commands/move-oaducobject.md) `-Identity -TargetPath [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | moves an object or a container to a container of the tree, not a container below itself |
| [`Remove-OADUCObject`](commands/remove-oaducobject.md) `-Identity [-Recursive]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | deletes an object or a container (with what it holds: `-Recursive`); one protected from accidental deletion is refused; asks to confirm |
| [`Set-OADUCObject`](commands/set-oaducobject.md) `-Identity [-Replace] [-Add] [-Remove] [-Clear] [-ProtectedFromAccidentalDeletion] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | changes the attributes of an object (values replaced, added, removed, cleared), as its properties and the Attribute Editor; protects it from accidental deletion, or no longer |

```powershell
Move-OADUCObject -Directory $Directory -Identity amartin -TargetPath "OU=Disabled Objects,$($Directory.Domain.DistinguishedName)"
Set-OADUCObject -Directory $Directory -Identity "OU=Staging,$($Directory.Domain.DistinguishedName)" -ProtectedFromAccidentalDeletion $false
Set-OADUCObject -Directory $Directory -Identity amartin -Replace @{ title = 'Accountant'; department = 'Finance' } -Add @{ otherTelephone = '05 49 00 00 02' } -Clear pager
Remove-OADUCObject -Directory $Directory -Identity "OU=Staging,$($Directory.Domain.DistinguishedName)" -Recursive
```

## The members of the groups

The members of a group, as Add to a group and the pages Members and Member Of of Active Directory
Users and Computers change them; the members (`-Members`) by distinguished name, account name or
name. A group holds what its scope lets it: a global group users, computers and global groups; a
universal group global and universal groups too; a domain local group any of them. Those already
members, or no longer, are left; an account is not removed from its primary group.

| Command | Does |
|---|---|
| [`Add-OADUCGroupMember`](commands/add-oaducgroupmember.md) `-Identity -Members [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | adds users, groups, computers or contacts to a group |
| [`Remove-OADUCGroupMember`](commands/remove-oaducgroupmember.md) `-Identity -Members [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | removes members from a group; asks to confirm |

```powershell
Add-OADUCGroupMember -Directory $Directory -Identity 'GL-Paris-Share-RW' -Members amartin, bdurand
Remove-OADUCGroupMember -Directory $Directory -Identity 'GL-Paris-Share-RW' -Members bdurand -Confirm:$false
```

## The accounts

The actions of Active Directory Users and Computers on an account, written to the domain controller
the domain is read from, then to the audit log; an add-on may refuse them. `-Identity` is a
distinguished name, an account name (`DOMAIN\name` too), a user principal name or a name, or the
objects of `Get-OADUCObject` and `Find-OADUCObject`, piped.

| Command | Does |
|---|---|
| [`Disable-OADUCAccount`](commands/disable-oaducaccount.md) `-Identity [-PassThru] [-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | disables a user or a computer, as Disable Account |
| [`Enable-OADUCAccount`](commands/enable-oaducaccount.md) `-Identity [-PassThru] [-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | enables a user or a computer, as Enable Account |
| [`Unlock-OADUCAccount`](commands/unlock-oaducaccount.md) `-Identity [-PassThru] [-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | unlocks a user locked out by its failed logons |
| [`Set-OADUCAccountPassword`](commands/set-oaducaccountpassword.md) `-Identity -NewPassword \| -Generate [-Kind] [-ChangePasswordAtLogon] [-Unlock] [-PassThru] [-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | resets the password of a user, as Reset Password: typed, or generated as long as its policy (its PSO) asks and given once; to change at the next logon, the account unlocked |

```powershell
Disable-OADUCAccount -Directory $Directory -Identity amartin
Set-OADUCAccountPassword -Directory $Directory -Identity amartin -Generate -ChangePasswordAtLogon -Unlock
```

## The passwords

| Command | Does |
|---|---|
| [`New-OADUCPassword`](commands/new-oaducpassword.md) `[-Kind] [-Length] [-WordCount] [-NoSymbol] [-AccountName] [-Language] [-Count] [-AsSecureString] [-Directory]` | generates a password of random characters or a passphrase of words (English or French), meeting the complexity of a domain and the minimum length of its password policy, without the names of the account |
| [`Get-OADUCDefaultPasswordPolicy`](commands/get-oaducdefaultpasswordpolicy.md) `[-Directory] [-Server] [-Credential] [-UseSsl]` | the password policy of the domain (its domain object): what applies to the accounts no PSO applies to |
| [`Get-OADUCResultantPasswordPolicy`](commands/get-oaducresultantpasswordpolicy.md) `-Identity [-Directory] [-Server] [-Credential] [-UseSsl]` | which PSO applies to a user, and why the others do not, as "View resultant password settings" of the Active Directory Administrative Center; the domain controller has the last word (msDS-ResultantPSO) |

With `-Identity`, `New-OADUCPassword` gives a password at least as long as the PSO of the account
asks: the generator of the console does the same for a reset or a new account.

```powershell
Get-OADUCResultantPasswordPolicy -Directory $Directory -Identity amartin
New-OADUCPassword -Directory $Directory -Identity amartin
```

## The fine-grained password policies

The password settings objects (PSO) of the domain, as the Active Directory Administrative Center
manages them: msDS-PasswordSettings objects of `CN=Password Settings Container,CN=System`, on Windows
and Samba AD (4.9 and later) domain controllers alike. A change is written to the domain controller
the domain is read from, then to the audit log; an add-on may refuse it. A value is changed only if
the domain still has the one read: a PSO another console changed meanwhile is refused. By default,
only the administrators of the domain read and change the PSOs.

| Command | Does |
|---|---|
| [`Show-OADUCPasswordSettings`](commands/show-oaducpasswordsettings.md) `[-Server] [-Credential] [-UseSsl] [-Directory] [-View] [-Identity] [-Language]` | opens the console of the PSOs, as the Active Directory Administrative Center: Password Settings (the PSOs, New, Properties, Delete in the menu of a right-click) and Resultant Password Settings |
| [`Get-OADUCFineGrainedPasswordPolicy`](commands/get-oaducfinegrainedpasswordpolicy.md) `[[-Name]] [-Directory] [-Server] [-Credential] [-UseSsl]` | the PSOs, by order of priority, with their settings and the users and groups they directly apply to |
| [`New-OADUCFineGrainedPasswordPolicy`](commands/new-oaducfinegrainedpasswordpolicy.md) `-Name -Precedence [-MinPasswordLength] [-PasswordHistoryCount] [-ComplexityEnabled] [-ReversibleEncryptionEnabled] [-MinPasswordAge] [-MaxPasswordAge] [-LockoutThreshold] [-LockoutDuration] [-LockoutObservationWindow] [-Description] [-ProtectedFromAccidentalDeletion] [-AppliesTo]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | creates a PSO, with the settings of the Administrative Center by default (protected from accidental deletion) |
| [`Set-OADUCFineGrainedPasswordPolicy`](commands/set-oaducfinegrainedpasswordpolicy.md) `-Name [-NewName] [-Precedence] [-MinPasswordLength] [-PasswordHistoryCount] [-ComplexityEnabled] [-ReversibleEncryptionEnabled] [-MinPasswordAge] [-MaxPasswordAge] [-LockoutThreshold] [-LockoutDuration] [-LockoutObservationWindow] [-Description] [-ProtectedFromAccidentalDeletion]` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | changes, renames, protects a PSO: only the settings given |
| [`Remove-OADUCFineGrainedPasswordPolicy`](commands/remove-oaducfinegrainedpasswordpolicy.md) `-Name` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | deletes a PSO; one protected from accidental deletion is kept; asks to confirm |
| [`Add-OADUCFineGrainedPasswordPolicySubject`](commands/add-oaducfinegrainedpasswordpolicysubject.md) `-Name -Subject` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | applies a PSO to users and groups (Directly Applies To) |
| [`Remove-OADUCFineGrainedPasswordPolicySubject`](commands/remove-oaducfinegrainedpasswordpolicysubject.md) `-Name -Subject` `[-Directory] [-Server] [-Credential] [-UseSsl] [-WhatIf] [-Confirm]` | stops applying it |

A duration is a `TimeSpan` (`180.00:00:00` is 180 days); a `MaxPasswordAge` of zero means that the
passwords never expire, a `LockoutDuration` of zero that the account stays locked until an
administrator unlocks it.

```powershell
New-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - Tier 1 Admins' -Precedence 20 -MinPasswordLength 16 -MaxPasswordAge 180.00:00:00 -LockoutThreshold 10 -AppliesTo 'GG-Tier1-Admins'
Set-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - Tier 1 Admins' -MinPasswordLength 18
Add-OADUCFineGrainedPasswordPolicySubject -Directory $Directory -Name 'PSO - Tier 1 Admins' -Subject 'adm-t1-bdurand'
```

## LAPS

The password of the local administrator of the computers, as LAPS keeps it in the directory:
Windows LAPS (`msLAPS-Password`, encrypted in `msLAPS-EncryptedPassword`) and legacy Microsoft LAPS
(`ms-Mcs-AdmPwd`). The passwords are confidential attributes: only the accounts given the right read
them, and each read that gives a password goes to the audit log, never the password. The expiration
of a computer is read with it (`LapsKind`, `LapsExpirationTime` of `Get-OADUCObject`).

An encrypted password is decrypted when the account is among the readers the policy of Windows LAPS
names: on Windows by the system, on Linux by OADUC with the key the domain controller gives (the
Group Key Distribution Service, called with the Samba Python bindings, `python3-samba`, and the
Kerberos ticket of the session). Only Windows domain controllers serve that key: a Samba AD domain
has no encrypted password.

| Command | Does |
|---|---|
| [`Get-OADUCLapsPassword`](commands/get-oaduclapspassword.md) `-Identity [-AsPlainText] [-IncludeHistory]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | the LAPS password of computers: its account, when it was set, when it expires, the password as a SecureString (a text with `-AsPlainText`), an encrypted one decrypted (or an error that says why not); with `-IncludeHistory` the passwords kept before it too (encrypted Windows LAPS) |
| [`Set-OADUCLapsPasswordExpiration`](commands/set-oaduclapspasswordexpiration.md) `-Identity [-WhenEffective] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | when the LAPS password of computers expires: now by default, so that the computer sets a new one at its next processing cycle |

```powershell
Get-OADUCLapsPassword -Directory $Directory -Identity PAR-WS-001 -AsPlainText
Set-OADUCLapsPasswordExpiration -Directory $Directory -Identity PAR-WS-001
```

## The permissions

Who may do what on an object, as the Security tab of Active Directory Users and Computers shows it
(Advanced Security Settings): its owner, whether it inherits the permissions of its container, and
each entry of its DACL in words. The names of the classes, attributes, property sets, extended
rights and validated writes are read once from the schema and the extended rights of the forest,
as Active Directory Users and Computers names them; an inherited entry says the container it comes
from.

The changes are those of Advanced Security Settings: an entry set on the object (the denied ones
first, the domain controller computing again those its descendants inherit), another owner, the
inheritance of the permissions of its container disabled or enabled again. Each one is asked first
to the add-ons, then written to the audit log (event IDs 1151-1154), the entry in SDDL.

| Command | Does |
|---|---|
| [`Get-OADUCObjectSecurity`](commands/get-oaducobjectsecurity.md) `-Identity` `[-Directory] [-Server] [-Credential] [-UseSsl]` | the permissions of objects: their owner, whether they inherit, their entries (`Permissions`): the account, Allow or Deny, the access (Full control, Read, Reset Password, Create User objects...), what it applies to, where an inherited one comes from |
| [`Get-OADUCObjectPermission`](commands/get-oaducobjectpermission.md) `-Identity [-Principal] [-Explicit]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | the entries of the permissions of objects: those of some accounts (`-Principal`, wildcards), those set on the object itself (`-Explicit`) |
| [`Add-OADUCObjectPermission`](commands/add-oaducobjectpermission.md) `-Identity -Principal -Rights [-Type] [-ObjectType] [-AppliesTo] [-InheritedObjectType] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | an entry set on objects: an account allowed or denied rights, for a class, an attribute, a property set, an extended right or a validated write, on the object, its descendants or those of a class |
| [`Remove-OADUCObjectPermission`](commands/remove-oaducobjectpermission.md) `-InputObject` or `-Identity -Principal [-Rights] [-Type] [-ObjectType] [-AppliesTo] [-InheritedObjectType]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | entries set on objects removed: those piped from `Get-OADUCObjectPermission`, or those of an account that match; never an inherited one |
| [`Set-OADUCObjectOwner`](commands/set-oaducobjectowner.md) `-Identity -Owner [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | another owner for objects |
| [`Disable-OADUCObjectInheritance`](commands/disable-oaducobjectinheritance.md) `-Identity [-KeepInherited]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | the permissions of their container no longer apply to objects: those they inherit kept as their own (`-KeepInherited`) or removed |
| [`Enable-OADUCObjectInheritance`](commands/enable-oaducobjectinheritance.md) `-Identity` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | the permissions of their container apply to objects again |

```powershell
(Get-OADUCObjectSecurity -Directory $Directory -Identity 'OU=Users,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com').Permissions |
    Format-Table Type, Principal, Access, AppliesTo, InheritedFrom
Get-OADUCObjectPermission -Directory $Directory -Identity amartin -Principal 'GG-Paris-Helpdesk'
Add-OADUCObjectPermission -Directory $Directory -Identity 'OU=Users,OU=Lyon,OU=Sites,DC=corp,DC=contoso,DC=com' -Principal 'GG-Paris-Helpdesk' `
    -Rights ControlAccess -ObjectType 'Reset Password' -AppliesTo Descendants -InheritedObjectType user
Get-OADUCObjectPermission -Directory $Directory -Identity 'OU=Users,OU=Lyon,OU=Sites,DC=corp,DC=contoso,DC=com' -Principal 'GG-Paris-Helpdesk' -Explicit |
    Remove-OADUCObjectPermission -Directory $Directory -WhatIf
```

## The delegation of control

The control of a container delegated to users or groups for common tasks, as the Delegation of
Control Wizard of Active Directory Users and Computers: each task sets on the container the entries
the wizard of Windows sets; the tasks of LAPS those of the attributes of LAPS the schema has.

| Command | Does |
|---|---|
| [`Get-OADUCDelegationTask`](commands/get-oaducdelegationtask.md) | the tasks: their name for the commands, their text, whether they are of LAPS or for SELF |
| [`Grant-OADUCDelegation`](commands/grant-oaducdelegation.md) `-Identity -Principal [-Task] [-Role] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | the control of containers delegated to accounts for tasks or roles |
| [`Revoke-OADUCDelegation`](commands/revoke-oaducdelegation.md) `-Identity -Principal [-Task] [-Role]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | the entries of tasks or roles taken back from accounts |
| [`Get-OADUCDelegation`](commands/get-oaducdelegation.md) `-Identity [-Principal]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | the tasks a container delegates, and to whom: granted, or partial |
| [`Show-OADUCDelegation`](commands/show-oaducdelegation.md) `[-Server] [-Credential] [-UseSsl] [-Directory] [-View] [-Language]` | opens the console of the delegation: the roles of the domain (New role, Edit role, Delete role, Delegate this role) and who holds what (Grant the missing entries again, Take back, Delegate Control) |

```powershell
Grant-OADUCDelegation -Directory $Directory -Identity 'OU=Users,OU=Lyon,OU=Sites,DC=corp,DC=contoso,DC=com' -Principal 'GG-Paris-Helpdesk' -Task ResetUserPasswords, UnlockUsers
Get-OADUCDelegation -Directory $Directory -Identity 'OU=Users,OU=Lyon,OU=Sites,DC=corp,DC=contoso,DC=com'
```

### The roles

A role is tasks of the wizard and permissions of its own under a name, defined once for the domain
in its configuration (`Delegation.Roles`, the same for every console), then granted to accounts on
containers. Which roles the containers give is read back from their entries: a role whose entries
are all there is granted; one with some of them only is partial, the drift from the role (changed
since it was granted, or an entry removed by hand).

| Command | Does |
|---|---|
| [`Get-OADUCDelegationRole`](commands/get-oaducdelegationrole.md) `[-Name]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | the roles of the domain: their name, description, tasks and own permissions |
| [`New-OADUCDelegationRole`](commands/new-oaducdelegationrole.md) `-Name [-Description] [-Task] [-Permission] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | a role defined in the configuration of the domain |
| [`Set-OADUCDelegationRole`](commands/set-oaducdelegationrole.md) `-Name [-NewName] [-Description] [-Task] [-Permission] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | a role changed or renamed |
| [`Remove-OADUCDelegationRole`](commands/remove-oaducdelegationrole.md) `-Name` `[-Directory] [-Server] [-Credential] [-UseSsl]` `[-WhatIf] [-Confirm]` | a role deleted from the configuration; the containers keep its entries |
| [`Get-OADUCRoleAssignment`](commands/get-oaducroleassignment.md) `[-Role] [-Principal] [-SearchBase]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | who holds which role, on which container: granted, or partial and how many entries are missing |

```powershell
New-OADUCDelegationRole -Name 'Helpdesk' -Description 'Passwords and unlocking' -Task ResetUserPasswords, UnlockUsers
Grant-OADUCDelegation -Identity 'OU=Users,OU=Lyon,OU=Sites,DC=corp,DC=contoso,DC=com' -Principal 'GG-Lyon-Helpdesk' -Role 'Helpdesk'
Get-OADUCRoleAssignment | Where-Object State -EQ 'Partial'
```

## DNS

The zones integrated in Active Directory and their records, read over LDAP for Windows and Samba
AD domains alike: the zones of the partitions DomainDnsZones and ForestDnsZones and of
`CN=MicrosoftDNS,CN=System`, the values of `dnsRecord` of their nodes ([MS-DNSP]). Written over LDAP
as the DNS server writes them: the serial of the zone incremented at each change, the node of a
last record deleted tombstoned. The DNS server of Samba AD answers a change at once; that of Windows
once it reads the directory again (every 3 minutes by default): a warning says so.

| Command | Does |
|---|---|
| [`Get-OADUCDnsZone`](commands/get-oaducdnszone.md) `[-Name] [-All]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | the zones: forward and reverse, where they are, their type, their dynamic updates, the aging of their records; the root hints and the trust anchors with `-All` |
| [`Get-OADUCDnsRecord`](commands/get-oaducdnsrecord.md) `-Zone [-Name] [-Type]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | the records of a zone: their name, type, data as the DNS console shows it, TTL, time stamp (none: static) |
| [`Add-OADUCDnsRecord`](commands/add-oaducdnsrecord.md) `-Zone -Name -Type -Data [-Preference] [-Priority] [-Weight] [-Port] [-TimeToLive] [-AgeRecord] [-CreatePtr] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | adds a record: host (A, AAAA) and its pointer, alias (CNAME), mail exchanger (MX), service location (SRV), text (TXT), pointer (PTR), name server (NS); one there already, or an alias sharing its name, refused |
| [`Set-OADUCDnsRecord`](commands/set-oaducdnsrecord.md) `-Record [-Data] [-Preference] [-Priority] [-Weight] [-Port] [-TimeToLive] [-AgeRecord] [-UpdatePtr] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | changes a record at once: only what is given changes; the pointer of a host moved with its address |
| [`Remove-OADUCDnsRecord`](commands/remove-oaducdnsrecord.md) `-Record [-RemovePtr]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | deletes a record, and the pointer of a host |
| [`New-OADUCDnsZone`](commands/new-oaducdnszone.md) `[-Name] [-NetworkId] [-Partition] [-DynamicUpdate] [-PrimaryServer] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | creates a primary zone integrated in Active Directory, forward or reverse (by its network), with its SOA and its NS |
| [`Set-OADUCDnsZone`](commands/set-oaducdnszone.md) `-Zone [-DynamicUpdate] [-AgingEnabled] [-NoRefreshInterval] [-RefreshInterval] [-PrimaryServer] [-ResponsiblePerson] [-Refresh] [-Retry] [-Expire] [-MinimumTimeToLive] [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | changes the properties of a zone: its dynamic updates, the aging of its records, its SOA |
| [`Remove-OADUCDnsZone`](commands/remove-oaducdnszone.md) `-Zone [-Force]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | deletes a zone with its records; the zone of the domain and `_msdcs` only with `-Force` |
| [`Show-OADUCDnsManager`](commands/show-oaducdnsmanager.md) `[-Server] [-Credential] [-UseSsl] [-Directory] [-Zone] [-Language]` | opens the console of the DNS, as the DNS Manager: the tree of the zones and of their folders, the records of the node selected |

```powershell
Get-OADUCDnsZone | Format-Table Name, Kind, Partition, DynamicUpdate, AgingEnabled
Get-OADUCDnsRecord -Zone corp.contoso.com -Type A, AAAA | Format-Table HostName, Data, TimeStamp
Add-OADUCDnsRecord -Zone corp.contoso.com -Name www -Type A -Data 10.0.1.80 -CreatePtr
Get-OADUCDnsRecord -Zone corp.contoso.com -Name www | Set-OADUCDnsRecord -Data 10.0.1.81 -UpdatePtr
New-OADUCDnsZone -NetworkId 10.0.2.0/24
Set-OADUCDnsZone -Zone corp.contoso.com -AgingEnabled $true -NoRefreshInterval 168 -RefreshInterval 168
```

## DHCP

The DHCP servers of the domain and of its network, as the DHCP console of Windows shows them: their
scopes, the range and the exclusions of each one, its reservations, its leases, and the options of
the server, of a scope, of a reservation. Three servers: the DHCP server of Windows Server over its
own RPC ([MS-DHCPM]: dhcpsapi.dll on Windows, the RPC client of Samba on Linux, with the identity of
the user), Kea over the REST API of its control agent, ISC dhcpd over OMAPI and its files (its
scopes and options read in `dhcpd.conf`, never written). The servers of Windows are those authorized
in the domain; Kea and ISC dhcpd those its configuration names (`Dhcp.Servers`), without their
secrets. Each change is asked to the add-ons of the domain and written to its audit log.

| Command | Does |
|---|---|
| [`Get-OADUCDhcpServer`](commands/get-oaducdhcpserver.md) `[-Name] [-ComputerName] [-KeaUri] [-KeaCredential] [-OmapiHost] [-OmapiPort] [-OmapiKey] [-ConfigurationPath] [-LeasesPath]` `[-Domain] [-Directory] [-Credential] [-UseSsl]` | the DHCP servers of the domain, or a server by its address: Windows Server, Kea, ISC dhcpd |
| [`Get-OADUCDhcpScope`](commands/get-oaducdhcpscope.md) `-DhcpServer [-ScopeId]` | the scopes of a server: network, mask, name, state, range, exclusions, lease duration |
| [`New-OADUCDhcpScope`](commands/new-oaducdhcpscope.md) `-DhcpServer -ScopeId -SubnetMask -PrefixLength -StartRange -EndRange [-Name] [-Description] [-Exclusion] [-LeaseDuration] [-Inactive]` | creates a scope, checked first (its range within its network, its exclusions within its range) |
| [`Set-OADUCDhcpScope`](commands/set-oaducdhcpscope.md) `-Scope [-Name] [-Description] [-State] [-StartRange] [-EndRange] [-Exclusion] [-LeaseDuration] [-PassThru]` | changes a scope: only what is given changes; its network and mask stay |
| [`Remove-OADUCDhcpScope`](commands/remove-oaducdhcpscope.md) `-Scope` | deletes a scope with its reservations, leases and options |
| [`Get-OADUCDhcpReservation`](commands/get-oaducdhcpreservation.md) `-Scope [-IPAddress]` | the reservations of a scope: address, MAC address, name, description |
| [`Add-OADUCDhcpReservation`](commands/add-oaducdhcpreservation.md) `-Scope -IPAddress -ClientId -Lease [-Name] [-Description] [-Type]` | reserves an address for a client, or makes a lease a reservation |
| [`Set-OADUCDhcpReservation`](commands/set-oaducdhcpreservation.md) `-Reservation [-IPAddress] [-ClientId] [-Name] [-Description] [-Type] [-PassThru]` | changes a reservation |
| [`Remove-OADUCDhcpReservation`](commands/remove-oaducdhcpreservation.md) `-Reservation` | deletes a reservation |
| [`Get-OADUCDhcpLease`](commands/get-oaducdhcplease.md) `-Scope [-State]` | the leases of a scope: address, client, state, end; the reservations no client holds |
| [`Remove-OADUCDhcpLease`](commands/remove-oaducdhcplease.md) `-Lease` | deletes a lease: its address may go to another client |
| [`Get-OADUCDhcpOption`](commands/get-oaducdhcpoption.md) `-DhcpServer -Scope -Reservation -Policy [-OptionId] [-PolicyName] [-VendorClass] [-UserClass]` | the options of the server, of a scope, of a reservation or of a policy; those of a user or vendor class (Windows) |
| [`Set-OADUCDhcpOption`](commands/set-oaducdhcpoption.md) `-DhcpServer -Scope -Reservation -Policy -OptionId -Value [-VendorClass] [-UserClass] [-PassThru]` | sets an option, its values checked as its definition wants them; of a policy, of a user or vendor class (Windows) |
| [`Remove-OADUCDhcpOption`](commands/remove-oaducdhcpoption.md) `-Option` | deletes an option: the clients get it from the level above |
| [`Get-OADUCDhcpOptionDefinition`](commands/get-oaducdhcpoptiondefinition.md) `-DhcpServer [-OptionId] [-VendorClass] [-Custom]` | the definitions of the options of a server: the standard ones, those of its administrator, those of its vendor classes |
| [`Add-OADUCDhcpOptionDefinition`](commands/add-oaducdhcpoptiondefinition.md) `-DhcpServer -OptionId -Name -Type [-Multiple] [-Description] [-VendorClass] [-RecordType] [-DefaultValue] [-PassThru]` | defines an option, as Set Predefined Options of the DHCP console of Windows or `option-def` of Kea |
| [`Set-OADUCDhcpOptionDefinition`](commands/set-oaducdhcpoptiondefinition.md) `-Definition [-Name] [-Description] [-DefaultValue] [-PassThru]` | changes the name, description and default value of a definition; its code and type stay |
| [`Remove-OADUCDhcpOptionDefinition`](commands/remove-oaducdhcpoptiondefinition.md) `-Definition` | deletes the definition of an option with its values; not a standard one |
| [`Get-OADUCDhcpClass`](commands/get-oaducdhcpclass.md) `-DhcpServer [-Name] [-Type]` | the user and vendor classes of a DHCP server of Windows |
| [`Add-OADUCDhcpClass`](commands/add-oaducdhcpclass.md) `-DhcpServer -Name -Type [-Data] [-DataHex] [-Description] [-PassThru]` | adds a user or vendor class: what its clients send (option 77, option 60) |
| [`Set-OADUCDhcpClass`](commands/set-oaducdhcpclass.md) `-Class [-Description] [-Data] [-DataHex] [-PassThru]` | changes the description and the data of a class |
| [`Remove-OADUCDhcpClass`](commands/remove-oaducdhcpclass.md) `-Class` | deletes a class, not one a policy names |
| [`Get-OADUCDhcpPolicy`](commands/get-oaducdhcppolicy.md) `-DhcpServer -Scope [-Name]` | the policies of a server or of a scope by their rank; the client classes of Kea, the classes of ISC dhcpd |
| [`New-OADUCDhcpPolicy`](commands/new-oaducdhcppolicy.md) `-DhcpServer -Scope -Name [-Condition] [-VendorClass] [-UserClass] [-MacAddress] [-ClientId] [-Fqdn] [-RelayAgent] [-CircuitId] [-RemoteId] [-SubscriberId] [-Description] [-Disabled] [-ProcessingOrder] [-Range] [-LeaseDuration] [-PassThru]` | creates a policy: its conditions, its ranges in its scope, its lease duration |
| [`Set-OADUCDhcpPolicy`](commands/set-oaducdhcppolicy.md) `-Policy [-NewName] [-Description] [-Enabled] [-ProcessingOrder] [-Condition] [-VendorClass] [-UserClass] [-MacAddress] [-ClientId] [-Fqdn] [-RelayAgent] [-CircuitId] [-RemoteId] [-SubscriberId] [-Range] [-LeaseDuration] [-PassThru]` | changes a policy: a condition given replaces that of its kind |
| [`Remove-OADUCDhcpPolicy`](commands/remove-oaducdhcppolicy.md) `-Policy` | deletes a policy with its options |
| [`Get-OADUCDhcpAuthorizedServer`](commands/get-oaducdhcpauthorizedserver.md) `[-DnsName]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | the DHCP servers authorized in the domain (`CN=NetServices` of the configuration of the forest) |
| [`Add-OADUCDhcpAuthorizedServer`](commands/add-oaducdhcpauthorizedserver.md) `-DnsName -IPAddress [-PassThru]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | authorizes a DHCP server, as `Add-DhcpServerInDC` |
| [`Remove-OADUCDhcpAuthorizedServer`](commands/remove-oaducdhcpauthorizedserver.md) `-AuthorizedServer [-DnsName] [-IPAddress]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | takes the authorization of a DHCP server out |
| [`Register-OADUCDhcpServer`](commands/register-oaducdhcpserver.md) `-Name -KeaUri [-UserName] -OmapiHost [-OmapiPort] [-KeyName] -ConfigurationPath [-LeasesPath]` `[-Directory] [-Server] [-Credential] [-UseSsl]` | adds a Kea or ISC dhcpd server to the configuration of the domain, for every console |
| [`Unregister-OADUCDhcpServer`](commands/unregister-oaducdhcpserver.md) `-Name` `[-Directory] [-Server] [-Credential] [-UseSsl]` | takes it out |
| [`Show-OADUCDhcpManager`](commands/show-oaducdhcpmanager.md) `[-Server] [-Credential] [-UseSsl] [-Directory] [-DhcpServer] [-Language]` | opens the console of the DHCP, as the DHCP console of Windows: the tree of the servers, their scopes and their folders, what the node selected holds |

```powershell
$dhcp = Get-OADUCDhcpServer -ComputerName dhcp1.corp.contoso.com
$scope = $dhcp | New-OADUCDhcpScope -ScopeId 10.0.4.0 -PrefixLength 24 -StartRange 10.0.4.50 -EndRange 10.0.4.250 -Name 'Lyon - Workstations'
$scope | Set-OADUCDhcpOption -OptionId 3 -Value 10.0.4.1
$scope | Get-OADUCDhcpLease | Where-Object HostName -Like 'lyo-prn-*' | Add-OADUCDhcpReservation
Get-OADUCDhcpServer -KeaUri http://kea01.corp.contoso.com:8000/ -KeaCredential (Get-Credential kea-api) | Get-OADUCDhcpScope
```

## The configuration

| Command | Does |
|---|---|
| [`Get-OADUCConfiguration`](commands/get-oaducconfiguration.md) `[-Directory] [-Server]` | the configuration in use, and where it comes from: the defaults of the module, with the configuration of the domain over them |
| [`Show-OADUCConfiguration`](commands/show-oaducconfiguration.md) `[-Server] [-Credential] [-UseSsl] [-Directory] [-Language]` | opens the window of the configuration of the domain: each setting, its value and its default, changed and saved in SYSVOL by an administrator of the domain |

Without `-Directory` nor `-Server`, the configuration of the last domain read. Each setting is in
the [configuration reference](configuration.md).

```powershell
(Get-OADUCConfiguration -Server dc.hardenbox.labo).DomainPath
```

## The audit log

| Command | Does |
|---|---|
| [`Get-OADUCAuditLog`](commands/get-oaducauditlog.md) `[-Path] [-Domain] [-Name] [-Action] [-Account] [-After] [-Before]` | what the consoles and the commands changed in the domain, newest first, each line checked |
| [`Show-OADUCAuditLog`](commands/show-oaducauditlog.md) `[-Path] [-Directory \| -Server [-Credential] [-UseSsl]] [-Language]` | opens the audit log in a window: filtered by period, domain, action and a search, the details of a change, the changes shown exported to CSV |
| [`Initialize-OADUCAuditShare`](commands/initialize-oaducauditshare.md) `[-Path] [-Directory \| -Server [-Credential]]` | prepares the share of the central audit log: a folder per tier, the permissions of the roles |
| [`Import-OADUCAuditLog`](commands/import-oaducauditlog.md) `-Path [-Destination] [-Remove] [-Directory \| -Server [-Credential]]` | moves the log of a console into the central log, each change in the folder of the tier of its account |
| [`Invoke-OADUCAuditRetention`](commands/invoke-oaducauditretention.md) `[-Path] [-RetentionMonths] [-Directory \| -Server]` | archives the months of the audit log older than its retention, then deletes their files |

`-Directory` (from `Get-OADUCDirectory`) or `-Server` gives the domain, whose configuration gives the
folder of the log (`Audit.Path`), its tiers and its retention; without them, the domain of the
computer is read. The share of the audit log of HGPM can be used: OADUC writes files of its own
(`...-oaduc.jsonl`). The actions are those of [the audit log](../features/audit-log.md#the-changes).

```powershell
$Directory = Get-OADUCDirectory -Server dc.hardenbox.labo
Initialize-OADUCAuditShare -Directory $Directory -Path \\files\ad-audit -WhatIf
Get-OADUCAuditLog -Path \\files\ad-audit -After (Get-Date).AddDays(-7) | Format-Table Time, Account, Action, Target
```

## The interface

| Command | Does |
|---|---|
| [`Start-OADUC`](commands/start-oaduc.md) `[-Language]` | opens the launcher: a tile for each console of OADUC: the users and computers, the password settings, the audit log |
| [`Get-OADUCInterfaceLanguage`](commands/get-oaducinterfacelanguage.md) `[-ListAvailable]` | the language of the interface of the consoles (`en-US`, `fr-FR`), for the texts of an add-on |

## The add-ons

| Command | Does |
|---|---|
| [`Register-OADUCAddOn`](commands/register-oaducaddon.md) `-Name -Contract [-Version] [-Edition] [-WindowLogo] [-BeforeChange] [-AuditEntry]` | for an add-on ([add-ons](../technical/add-ons.md)): registers it when it is imported, with its hooks |
| [`Get-OADUCAddOnConfiguration`](commands/get-oaducaddonconfiguration.md) `-Name [-Directory]` | for an add-on: a copy of its settings for the domain (`AddOns.<name>`) |
| [`Save-OADUCAddOnConfiguration`](commands/save-oaducaddonconfiguration.md) `-Directory -Name -Settings` | for an add-on: writes its settings for the domain, the others as they are (an administrator of the domain) |

```powershell
# In the module of the add-on (OADUC.Contoso.psm1): a ticket needed before each change.
Register-OADUCAddOn -Name 'OADUC.Contoso' -Contract 1 -BeforeChange {
    param($Directory)
    if (-not $env:CONTOSO_TICKET) { throw 'Type the ticket of the change first.' }
}
```

## The updates and the log of the system

| Command | Does |
|---|---|
| [`Test-OADUCUpdate`](commands/test-oaducupdate.md) `[-Prerelease] [-Quiet] [-Repository]` | tells whether a newer version of OADUC, or of its add-ons, is on the PowerShell Gallery, and the command that installs it |
| [`Register-OADUCEventSource`](commands/register-oaduceventsource.md) | registers the event source OADUC of the Windows event log, once per computer, as an administrator; on Linux the events go to syslog/journald, with nothing to register |

## What they return

| Type | From | Main properties |
|---|---|---|
| `OADUCDirectory` | `Import-OADUCDirectory` | `DomainName`, `NetBiosName`, `Domain`, `Source`, `IsReadOnly`, `Account`, `IsDomainAdministrator`, `AuditTier` |
| `OADUCLdapDirectory` | `Get-OADUCDirectory` | those of `OADUCDirectory`, and `Server`, `ServerType`, `ServerVersion`, `PdcEmulator` |
| `OADUCContainer` | `.Domain`, `.Children` | `Name`, `DistinguishedName`, `Kind`, `Description`, `IsAdvanced`, `CreatableClasses`, `Children`, `Parent` |
| `OADUCObject` | `Get-OADUCObject`, `.GetObjects()` | `Name`, `DistinguishedName`, `ObjectClass`, `Description`, `ObjectGuid`, `ObjectSid`, `WhenCreated`, `WhenChanged`, `IsAdvanced` |
| `OADUCUser` | `Get-OADUCObject` | those of `OADUCObject`, and `SamAccountName`, `UserPrincipalName`, `DisplayName`, `GivenName`, `Surname`, `Mail`, `IsDisabled`, `PasswordNeverExpires`, `LockoutTime`, `LastLogon`, `PasswordLastSet`, `AccountExpires`, `MemberOf` |
| `OADUCGroup` | `Get-OADUCObject` | those of `OADUCObject`, and `SamAccountName`, `Scope` (`DomainLocal`, `Global`, `Universal`), `IsSecurity`, `IsBuiltin`, `Mail`, `ManagedBy`, `MemberOf` |
| `OADUCComputer` | `Get-OADUCObject` | those of `OADUCObject`, and `SamAccountName`, `DnsHostName`, `OperatingSystem`, `OperatingSystemVersion`, `IsDisabled`, `IsDomainController`, `IsReadOnlyDomainController`, `LastLogon`, `MemberOf` |
| `OADUCContact` | `Get-OADUCObject` | those of `OADUCObject`, and `DisplayName`, `GivenName`, `Surname`, `Mail`, `MemberOf` |
| `OADUC.AuditEntry` | `Get-OADUCAuditLog` | `Time`, `Domain`, `Server`, `Account`, `Computer`, `Action`, `Target`, `ObjectClass`, `ObjectName`, `Tier`, `Details`, `Check` |
| `OADUC.AuditShareFolder` | `Initialize-OADUCAuditShare` | `Path`, `Writers`, `Readers`, `Sddl` |
| `OADUC.AuditImport` | `Import-OADUCAuditLog` | `File`, `Tier`, `Account`, `Computer`, `Changes` |
| `OADUC.AuditRetention` | `Invoke-OADUCAuditRetention` | `Month`, `Files`, `Archive` |
| `OADUC.AddOn` | `Register-OADUCAddOn` | `Name`, `Edition`, `Version`, `Contract`, `State`, `Reason`, `Path` |
| `OADUC.Update` | `Test-OADUCUpdate` | `Name`, `InstalledVersion`, `LatestVersion`, `UpdateAvailable`, `Published`, `UpdateCommand`, `AddOns`, `Package` |
| `OADUC.EventSource` | `Register-OADUCEventSource` | `Source`, `Log`, `Created` |
| `OADUCDnsZone` | `Get-OADUCDnsZone` | `Name`, `DistinguishedName`, `Partition` (`Domain`, `Forest`, `Legacy`), `Kind` (`Forward`, `Reverse`, `RootHints`, `TrustAnchors`), `ZoneType`, `DynamicUpdate`, `AgingEnabled`, `NoRefreshInterval`, `RefreshInterval`, `ScavengingServers` |
| `OADUCDnsRecord` | `Get-OADUCDnsRecord` | `Zone`, `Name`, `HostName`, `Type`, `Data`, `TimeToLive`, `TimeStamp`, `Address`, `Target`, `Preference`, `Priority`, `Weight`, `Port`, `Text`, and for the SOA `SerialNumber`, `PrimaryServer`, `ResponsiblePerson`, `Refresh`, `Retry`, `Expire`, `MinimumTimeToLive` |
| `OADUCDelegationRole` | `Get-OADUCDelegationRole` | `Name`, `Description`, `Tasks`, `Permissions` |
| `OADUCRoleAssignment` | `Get-OADUCRoleAssignment`, `Grant-OADUCDelegation -Role -PassThru` | `Role`, `Principal`, `Sid`, `DistinguishedName`, `State` (`Granted`, `Partial`), `Missing` |
| `PSCustomObject` | `Get-OADUCConfiguration` | `DefaultPath`, `Domain`, `DomainPath`, `DomainFileExists`, `Problem`, `Configuration` |
