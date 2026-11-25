<p align="center"><img src="OADUC/Resources/oaduc.png" alt="OADUC" width="128"></p>

# OADUC

[![CI](https://github.com/JM2K69/OADUC/actions/workflows/ci.yml/badge.svg)](https://github.com/JM2K69/OADUC/actions/workflows/ci.yml)
[![Documentation](https://github.com/JM2K69/OADUC/actions/workflows/docs.yml/badge.svg)](https://jm2k69.github.io/OADUC/en/)

**OADUC** (Open Active Directory Users and Computers) is a console for the users and computers of a
domain, in the spirit of Active Directory Users and Computers, written in PowerShell 7 with an
[Avalonia](https://avaloniaui.net/) interface. It runs on **Windows and Linux**, and manages
**Samba AD** and **Windows Active Directory** domains alike.

**Documentation: <https://jm2k69.github.io/OADUC/en/>** ([français](https://jm2k69.github.io/OADUC/fr/))

OADUC is in alpha (0.1.0): its foundation and the console of the users and computers are done;
LAPS, the delegation, DNS and DHCP come with the next versions. It is not on the PowerShell Gallery
yet.

![The launcher of OADUC](docs/assets/screenshots/01-launcher.png)

## What it does

OADUC is built in lots:

| Lot | What | State |
|---|---|---|
| 0 | The foundation: LDAP (Windows and Samba domain controllers, from Windows and Linux, Kerberos or LDAPS), SYSVOL, the configuration of the domain, the technical log and the log of the system, the languages (English, French), the audit log, the add-ons, the updates, the directory of a domain in PowerShell classes, the security descriptors and the well-known accounts; the launcher and the audit log window | 0.1.0-alpha |
| 1 | The users and computers console, as Active Directory Users and Computers (dsa.msc): the tree of the organizational units and containers, the objects, the search, their properties and actions | 0.1.0-alpha |
| 2 | LAPS | to come |
| 3 | The delegation by roles (RBAC): the editor of the permissions of an object, the delegation | to come |
| 4 | DNS, over LDAP | to come |
| 5 | DHCP: Windows Server, Kea (REST), ISC dhcpd | to come |

What version 0.1.0 has:

- **Users and Computers**: `Show-OADUCUsersAndComputers`, the console of the domain as Active
  Directory Users and Computers: the tree of the organizational units and containers, the objects
  of a container read when it is selected, the search, the properties of an object; New (users,
  groups, computers, contacts, organizational units), Enable, Disable and Reset Password (a
  password generated as long as the PSO of the account asks), Move, Delete (the protection from
  accidental deletion), Rename, the members of the groups; in the menus of a right-click.
- **Password Settings**: `Show-OADUCPasswordSettings`, the fine-grained password policies (PSO) of
  the domain as the Active Directory Administrative Center manages them: created, changed, applied
  and deleted, and the one a user or a group gets, and why (the rules of Windows and of Samba AD).
- **The directory of a domain**: `Get-OADUCDirectory` reads the domain, its organizational units,
  its containers and its builtin domain as Active Directory Users and Computers shows them, with
  the rights of the account (the classes of objects it may create in each container).
- **Central configuration**: one file in the SYSVOL of the domain
  (`SYSVOL\<domain>\OADUC\Configuration.psd1`), the same for every console, written by the
  administrators of the domain only, read as data.
- **Audit log**: each change the consoles and the commands make in the domain, one line chained to
  the previous one, on a share with a folder per tier (it can be the share of HGPM: OADUC writes
  files of its own); read in a window, `Show-OADUCAuditLog`, or with `Get-OADUCAuditLog`. Each change
  and each error goes to the log of the system too (the Windows event log, syslog/journald), for a
  SIEM.
- **Add-ons**: modules `OADUC.<name>` that give the logo of the windows, refuse a change (a ticket
  first) or complete the lines of the audit log.
- **Launcher**: `Start-OADUC`, a tile for each console: the users and computers, the password settings, the audit log.

Everything is also a PowerShell command (`Get-OADUCDirectory`, `Get-OADUCConfiguration`,
`Get-OADUCAuditLog`...): see the
[command reference](https://jm2k69.github.io/OADUC/en/reference/commands/).

## Requirements

- PowerShell **7.4 or later**, on Windows or Linux.
- A domain: Samba AD or Windows Active Directory.
- On Windows: the identity of the session (Kerberos), or `-Credential`.
- On Linux: a Kerberos ticket (`kinit user@REALM`), the OpenLDAP client library (`libldap2`), the
  SASL GSSAPI module (`libsasl2-modules-gssapi-mit` on Debian and Ubuntu), `smbclient` for SYSVOL
  and the shares, and `python3-samba` for the audit log on a share.
- The windows: the Avalonia runtime, downloaded from nuget.org the first time a window opens, each
  package checked against its pinned SHA-512. For a computer without internet,
  `OADUC/Avalonia/Get-AvaloniaBinaries.ps1` installs it beforehand.

The details are in
[Installation](https://jm2k69.github.io/OADUC/en/getting-started/installation/).

## Quick start

From the PowerShell Gallery, once OADUC is published there:

```powershell
Install-PSResource -Name OADUC -Prerelease -Scope CurrentUser
Start-OADUC
```

From the repository:

```powershell
git clone https://github.com/JM2K69/OADUC.git
cd OADUC
pwsh -File CI/03_Build.ps1          # builds OADUC/OADUC.psm1 from Code/
Import-Module ./OADUC/OADUC.psd1
Start-OADUC                         # the launcher; or Show-OADUCAuditLog -Server dc.example.com
```

On Linux, get a Kerberos ticket first (`kinit`).

## Development

The sources are in `Code/` (classes, private and public functions); `CI/03_Build.ps1`
concatenates them into `OADUC/OADUC.psm1`, which is not versioned. The tests need Pester 5.5+:

```powershell
pwsh -File CI/Invoke-Tests.ps1
```

The CI runs them on Windows and Linux (the windows included, on Xvfb on Linux), and the tests of the
directory and of the audit log against a Samba AD domain controller. The architecture and the formats are described in
the [technical documentation](https://jm2k69.github.io/OADUC/en/technical/architecture/); see
[contributing.md](contributing.md) to contribute, and [SECURITY.md](SECURITY.md) to report a
vulnerability.

## License

[Apache License 2.0](LICENSE), with its [NOTICE](NOTICE): a redistribution of OADUC, or a work
derived from it (a fork included), keeps the NOTICE and its credit, and says what it changed.
OADUC is developed by JM2K69. It is derived from
[HGPM](https://github.com/JM2K69/PSGPOTools), a module of the same author: its foundation (LDAP, SYSVOL, the configuration, the logs, the audit log, the add-ons, the
updates, the Avalonia interface) was copied from HGPM and renamed, as the NOTICE says.
