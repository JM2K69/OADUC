<p align="center"><img src="OADUC/Resources/oaduc.png" alt="OADUC" width="128"></p>

# OADUC

[![CI](https://github.com/JM2K69/OADUC/actions/workflows/ci.yml/badge.svg)](https://github.com/JM2K69/OADUC/actions/workflows/ci.yml)
[![Documentation](https://github.com/JM2K69/OADUC/actions/workflows/docs.yml/badge.svg)](https://jm2k69.github.io/OADUC/en/)

> [!IMPORTANT]
> **OADUC will be included in [HGPM](https://github.com/JM2K69/PSGPOTools)**, the module it is derived from:
> its consoles and its commands come with the next version of HGPM. OADUC will then have a last version,
> 0.1.1, and will not be developed on its own any more. Until then, OADUC 0.1.0 stays on the PowerShell
> Gallery and works as it is.

**OADUC** (Open Active Directory Users and Computers) is a console for the users and computers of a
domain, in the spirit of Active Directory Users and Computers, written in PowerShell 7 with an
[Avalonia](https://avaloniaui.net/) interface. It runs on **Windows and Linux**, and manages
**Samba AD** and **Windows Active Directory** domains alike.

**Documentation: <https://jm2k69.github.io/OADUC/en/>** ([français](https://jm2k69.github.io/OADUC/fr/))

OADUC 0.1.0 is its first release: its foundation, the consoles of the users and computers, of the
password settings, of the delegation, of the DNS, of the DHCP and of the sites, the Directory Editor, and
LAPS. It is on the [PowerShell Gallery](https://www.powershellgallery.com/packages/OADUC).

![The launcher of OADUC](docs/assets/screenshots/01-launcher.png)

## What it does

OADUC is built in lots:

| Lot | What | State |
|---|---|---|
| 0 | The foundation: LDAP (Windows and Samba domain controllers, from Windows and Linux, Kerberos or LDAPS), SYSVOL, the configuration of the domain, the technical log and the log of the system, the languages (English, French), the audit log, the add-ons, the updates, the directory of a domain in PowerShell classes, the security descriptors and the well-known accounts; the launcher and the audit log window | 0.1.0 |
| 1 | The users and computers console, as Active Directory Users and Computers (dsa.msc): the tree of the organizational units and containers, the objects, the search, their properties and actions | 0.1.0 |
| 2 | LAPS: the passwords of Windows LAPS (encrypted ones too) and of legacy LAPS | 0.1.0 |
| 3 | The delegation by roles (RBAC): the editor of the permissions of an object, the delegation of control, its roles and the console Delegation and Roles | 0.1.0 |
| 4 | DNS, over LDAP: the DNS Manager, its zones and records read and written, their permissions, the delegation of the DNS | 0.1.0 |
| 5 | DHCP: the DHCP console, the scopes, leases, reservations and options of Windows Server (MS-DHCPM), Kea (REST) and ISC dhcpd (OMAPI), the authorization of the servers | 0.1.0 |
| 6 | Sites and Services, as dssite.msc: the sites, subnets, site links and their schedules, bridges, servers and connections; the Directory Editor, the equivalent of ADSI Edit: every naming context, its entries and their attributes | 0.1.0 |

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
- **LAPS**: the password of the local administrator of a computer (Windows LAPS, encrypted ones
  too, and legacy LAPS) on the LAPS page of its properties: read when asked, expired, its history.
- **Delegation and Roles**: `Show-OADUCDelegation`, the Security page of an object, the delegation
  of control, the roles of the domain, and who holds what on its containers and DNS zones.
- **DNS Manager**: `Show-OADUCDnsManager`, the DNS of the domain as the DNS Manager over LDAP, for
  Windows and Samba AD alike: its forward and reverse zones and their records, made, changed and
  deleted, their properties (SOA, dynamic updates, aging), their permissions and their delegation.
- **DHCP**: `Show-OADUCDhcpManager`, the DHCP servers as the DHCP console of Windows: those of
  Windows Server (over their RPC, from Windows and Linux), Kea and ISC dhcpd; their scopes, address
  pools, leases, reservations and options, made, changed and deleted; the authorization of the
  servers in the domain.
- **Sites and Services**: `Show-OADUCSitesAndServices`, the topology of the replication of the forest
  as Active Directory Sites and Services: its sites, subnets, site links and their schedules,
  bridges, servers and connections, made, changed and deleted over LDAP.
- **Directory Editor**: `Show-OADUCDirectoryEditor`, the equivalent of ADSI Edit: every entry of every
  naming context and its attributes, read only until the changes are allowed for the session, the
  schema never written.
- **The directory of a domain**: `Get-OADUCDirectory` reads the domain, its organizational units,
  its containers and its builtin domain as Active Directory Users and Computers shows them, with
  the rights of the account (the classes of objects it may create in each container).
- **Central configuration**: one file in the SYSVOL of the domain
  (`SYSVOL\<domain>\OADUC\Configuration.psd1`), the same for every console, written by the
  administrators of the domain only, read as data; changed in a window, `Show-OADUCConfiguration`
  (the groups of Tier 1 that see only what they manage, the audit log, the passwords).
- **Audit log**: each change the consoles and the commands make in the domain, one line chained to
  the previous one, on a share with a folder per tier (it can be the share of HGPM: OADUC writes
  files of its own); read in a window, `Show-OADUCAuditLog`, or with `Get-OADUCAuditLog`. Each change
  and each error goes to the log of the system too (the Windows event log, syslog/journald), for a
  SIEM.
- **Add-ons**: modules `OADUC.<name>` that give the logo of the windows, refuse a change (a ticket
  first) or complete the lines of the audit log.
- **Launcher**: `Start-OADUC`, a tile for each console: the users and computers, the password settings,
  the delegation, the DNS, the DHCP, the sites, the Directory Editor, the audit log, the configuration.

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

From the PowerShell Gallery:

```powershell
Install-PSResource -Name OADUC -Scope CurrentUser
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
