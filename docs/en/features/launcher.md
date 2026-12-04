# The launcher

`Start-OADUC` opens the launcher of OADUC: a tile for each of its consoles. A click on a tile opens
the console, in the language of the launcher, in a PowerShell process of its own (the same pwsh and
OADUC, without the profile): several consoles can be open at once, a console that fails does not
close the others, and they stay open once the launcher is closed. The tile of an open console is
disabled until its window is closed.

```powershell
Import-Module OADUC
Start-OADUC
Start-OADUC -Language fr-FR      # the launcher and the consoles in French
```

![The launcher](../assets/screenshots/01-launcher.png)

## The consoles

| Console | Command | What it does |
|---|---|---|
| [Users and Computers](users-and-computers.md) | `Show-OADUCUsersAndComputers` | The users, groups, computers and organizational units of the domain, as Active Directory Users and Computers (dsa.msc) |
| [Password Settings](password-settings.md) | `Show-OADUCPasswordSettings` | The fine-grained password policies (PSO) of the domain and the ones a user or a group gets, as the Active Directory Administrative Center |
| [Delegation and Roles](delegation.md) | `Show-OADUCDelegation` | The roles of the domain, who holds them and where, the tasks delegated and their drift |
| [DNS Manager](dns.md) | `Show-OADUCDnsManager` | The DNS zones of the domain integrated in Active Directory and their records, as the DNS Manager |
| [DHCP](dhcp.md) | `Show-OADUCDhcpManager` | The DHCP servers of Windows, Kea and ISC dhcpd: their scopes, leases, reservations and options, as the DHCP console |
| [Audit Log](audit-log.md) | `Show-OADUCAuditLog` | What the consoles and the commands changed in the domain: who, when, from where, on which object |
| [Configuration](../reference/configuration.md#configuration-window) | `Show-OADUCConfiguration` | The settings of OADUC for the domain: the audit log, the passwords, what the accounts that manage a part of it see |

LAPS is in the console of the users and computers (the LAPS page of a computer).

A tile opens its console with its default parameters: the domain of the computer. Its tooltip
gives its command. To give a console parameters (`-Server`, `-Credential`, `-Path`...), run its
command instead. When a console cannot open, the launcher says why under its tiles, and the
[technical log](audit-log.md#technical-log) has the details.

## Language and theme

- **The list of languages** (English, Français) changes the language of the launcher at once, and
  of the consoles opened after. The choice is kept in the settings of the user: `Start-OADUC`
  starts on it the next time; `Start-OADUC -Language` still chooses another one. Without a choice,
  the language of the session, in English when OADUC has no translation for it.
- **Dark mode / Light mode** changes the theme of every window of OADUC: the launcher, the consoles
  open and those opened after. The choice is kept in the settings of the user too: the consoles
  open in their own processes follow it within a second, and the next start begins on it. Before
  any choice, the windows take the theme of the system.

The settings of the user are `settings.json` in `%APPDATA%\OADUC` on Windows, `~/.config/OADUC` on
Linux: the language and the theme only. The settings of the domain are in its
[configuration](../reference/configuration.md).

## About { #about }

**About**, at the right of the header, says which OADUC this is: the version of the module
installed (with the add-ons loaded), the folder it runs from, the version of PowerShell and the
system. An add-on installed and not loaded is named there, with why. It links to the documentation
(in the language of the launcher) and to the source code, under the Apache License 2.0. The links
open in the browser of the system; **Close**, or Escape, goes back to the tiles.

![About in the launcher](../assets/screenshots/02-launcher-about.png)
