# First steps

## Start with the launcher

```powershell
Import-Module OADUC
Start-OADUC
```

[The launcher](../features/launcher.md) has a tile for each console of OADUC: **Users and
Computers**, **Password Settings** and the **Audit Log**. A click opens the console on the domain of the computer, in the language chosen in its list. Each console is also a
command, which takes the parameters the tile does not give, as below.

The first time a window opens, OADUC downloads and installs the Avalonia runtime of the computer,
once ([installation](installation.md#the-avalonia-runtime)).

![The launcher](../assets/screenshots/01-launcher.png)

## Language and theme

The list at the top of the launcher (**English**, **Français**) changes the language of the
launcher at once, and of the consoles opened after; **Dark mode** / **Light mode** changes the
theme of every window of OADUC. Both are kept for the next time.

```powershell
Start-OADUC -Language fr-FR              # the launcher and its consoles in French
Show-OADUCAuditLog -Language fr-FR       # a console alone, in French
```

Without `-Language`, the launcher starts on the language last chosen, else on the language of the
session, in English when OADUC has no translation for it.

## The users and computers

The tile **Users and Computers**, or its command, opens the console of the domain, as Active
Directory Users and Computers: the tree of the domain, the objects of a container, the search, the
properties of an object, and the actions in the menu of a right-click: New, Reset Password, Move,
Delete, Rename, Add to a group...

```powershell
Show-OADUCUsersAndComputers                              # the domain of the computer
Show-OADUCUsersAndComputers -Server dc.hardenbox.labo    # Linux: a Kerberos ticket first (kinit)
```

![The console of the users and computers](../assets/screenshots/05-users-computers.png)

On a computer in no domain, it shows the sample domain of OADUC, as a demonstration: its changes
stay in memory. See [Users and Computers](../features/users-and-computers.md).

The tile **Password Settings** (`Show-OADUCPasswordSettings`) opens the fine-grained password
policies (PSO) of the domain, as the Active Directory Administrative Center: see
[Password Settings](../features/password-settings.md).

## The audit log

The tile **Audit Log**, or its command, shows what the consoles and the commands changed in the
domain: who, when, from which computer, on which object.

```powershell
Show-OADUCAuditLog                                       # the domain of the computer
Show-OADUCAuditLog -Server dc.hardenbox.labo             # Linux: a Kerberos ticket first (kinit)
Show-OADUCAuditLog -Path \\files.hardenbox.labo\ad-audit
```

![The audit log](../assets/screenshots/03-audit-log.png)

The window reads the domain once shown, and the folder of the log from its configuration
(`Audit.Path`): a share for every console of the domain. Without it, the log is the one of your
account only, in your data folder. See [the audit log](../features/audit-log.md) to put it on a
share.

## Read the domain { #read-the-domain }

`Get-OADUCDirectory` reads the domain as Active Directory Users and Computers shows it: the domain,
its organizational units, its containers (`CN=Users`, `CN=Computers`...) and its builtin domain,
with the rights of the account. It works with Windows and Samba domain controllers, from Windows
and Linux.

```powershell
# Linux: a Kerberos ticket first
kinit administrator@HARDENBOX.LABO

$domain = Get-OADUCDirectory -Server dc.hardenbox.labo
$domain | Select-Object DomainName, NetBiosName, Server, ServerType, Account, IsDomainAdministrator, AuditTier
$domain.GetContainers() | Select-Object Name, Kind, DistinguishedName
$domain.FindContainer('CN=Users,DC=hardenbox,DC=labo').CanCreate('user')   # may the account create a user there?
```

Without `-Server`, OADUC reads the domain from its PDC emulator, found by the computer itself when
it is a domain controller, else through the domain of the computer (Windows, or `smb.conf` /
`krb5.conf` on Linux). Give the domain controller by its DNS name when it cannot: Kerberos needs
the name, not the IP address.

- `-Credential` reads it with another account; on Linux, with `-UseSsl` (LDAPS): a password is
  never sent over plain LDAP.
- The containers shown only in the advanced view (`CN=System` and what is in it) are not read.
- The objects of a container are read when they are asked for, container by container, never the
  whole domain at once: `Get-OADUCObject` (below).

## The objects of a container { #the-objects-of-a-container }

`Get-OADUCObject` gives the objects of a container, as the list of Active Directory Users and
Computers shows them, by name: its users, groups, computers (the managed service accounts too),
contacts and other objects, one level. The containers of the container are not objects: the tree
of the domain has them, and they can be piped to the command.

```powershell
Get-OADUCObject -Directory $domain -Container "CN=Users,$($domain.Domain.DistinguishedName)"
Get-OADUCObject -Directory $domain -Container "OU=Domain Controllers,$($domain.Domain.DistinguishedName)" -Type Computer |
    Format-Table Name, DnsHostName, OperatingSystem, IsDomainController
$domain.GetContainers() | Get-OADUCObject -Directory $domain -Type User | Where-Object IsDisabled
```

`Find-OADUCObject` finds the objects of a container and of those below it (the domain by default)
whose name, display name, given name, surname or account begins with the text, as Find of Active
Directory Users and Computers; "Alice Martin" finds the given name and the surname together. The
first 1000 by default (`-First 0`: all).

```powershell
Find-OADUCObject -Directory $domain -Name 'martin'
Find-OADUCObject -Directory $domain -Name 'adm' -Type Group | Format-Table Name, Scope, DistinguishedName
```

`Get-OADUCObjectProperty` reads every attribute of an object and gives its pages, as the
properties of Active Directory Users and Computers show them for its kind: General, Account (its
logon names and its options), Member Of (its primary group included), the Members of a group,
Object... `-Advanced` adds the page Attributes: every attribute and its values. In the console, a
double-click on an object, or **Properties** in the menu of the list, opens them in a window, its
pages listed on the left.

```powershell
$sheet = Get-OADUCObjectProperty -Directory $domain -DistinguishedName "CN=Administrator,CN=Users,$($domain.Domain.DistinguishedName)"
$sheet.Pages.Name
$sheet.GetPage('Account').Fields | Format-Table Label, Value, Checked
$sheet.GetPage('Member Of').Items | Format-Table Name, Folder, IsPrimary
```

`New-OADUCPassword` generates a password of random characters, or a passphrase of English or French
words (`-Kind Passphrase`), drawn by the cryptographic random generator. Each meets the complexity of
a domain; with `-Directory`, it is at least as long as the password policy of the domain asks, and
with `-AccountName` it holds no part of the names of the account. The defaults are the settings
`Password.*` of the [configuration](../reference/configuration.md#password).

```powershell
New-OADUCPassword
New-OADUCPassword -Kind Passphrase -Language fr-FR
New-OADUCPassword -Directory $domain -AccountName 'amartin', 'Alice Martin' -Count 5
# As long as the fine-grained password policy (PSO) of the account asks
New-OADUCPassword -Directory $domain -Identity 'adm-t0-amartin'
Get-OADUCResultantPasswordPolicy -Directory $domain -Identity 'adm-t0-amartin'
```

The actions on an account change the domain: `Disable-OADUCAccount`, `Enable-OADUCAccount`,
`Unlock-OADUCAccount`, `Set-OADUCAccountPassword` (typed, or `-Generate`: given once). Each one
supports `-WhatIf`, and goes to the [audit log](../features/audit-log.md). In the console, they are
in the menu of the list (right-click an account).

```powershell
Disable-OADUCAccount -Directory $domain -Identity amartin -WhatIf
Set-OADUCAccountPassword -Directory $domain -Identity amartin -Generate -ChangePasswordAtLogon
```

Each object says what it is (`ObjectClass`) and what the list needs: a user its account
(`SamAccountName`, `UserPrincipalName`), whether it is disabled or locked out (`IsDisabled`,
`LockoutTime`), its last logon (`LastLogon`, up to two weeks behind); a group its scope and type
(`Scope`, `IsSecurity`); a computer its system and whether it is a domain controller. The objects
kept for the advanced view come with `-Advanced`.

Without a domain, `Import-OADUCDirectory` reads one from a JSON file, its changes kept in memory: a
sample is shipped with the module.

```powershell
Import-OADUCDirectory -Path (Join-Path (Split-Path (Get-Module OADUC).Path) 'Samples' 'Directory.sample.json')
```

## The configuration of the domain

Reading the domain reads its configuration of OADUC too: `Configuration.psd1` in
`SYSVOL\<domain>\OADUC`, the same for every console of the domain, written by its administrators
only. It holds only the settings it changes; the others keep the defaults of the module.
`Get-OADUCConfiguration` says where it is, whether it exists, and the values in use.

```powershell
Get-OADUCConfiguration -Server dc.hardenbox.labo
Get-OADUCConfiguration -Directory $domain | Select-Object -ExpandProperty Configuration
```

See [the configuration](../reference/configuration.md).

## From the command line

Everything the windows do is also a command, for scripts and scheduled tasks:

```powershell
$domain = Get-OADUCDirectory -Server dc.hardenbox.labo
Get-OADUCAuditLog -After (Get-Date).AddDays(-7) | Format-Table Time, Account, Action, Target, Check
Invoke-OADUCAuditRetention -Directory $domain -WhatIf
```

See [the commands](../reference/commands.md).
