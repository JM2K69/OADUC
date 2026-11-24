# First steps

## Start with the launcher

```powershell
Import-Module OADUC
Start-OADUC
```

[The launcher](../features/launcher.md) has a tile for each console of OADUC: for now the
**Audit Log**; the console of the users and computers comes with the next lot. A click opens the
console on the domain of the computer, in the language chosen in its list. Each console is also a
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
- The objects (users, groups, computers) come with the console of the users and computers.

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
