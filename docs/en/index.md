# OADUC

**OADUC** (Open Active Directory Users and Computers) is a console for the users and computers of
a domain, in the spirit of Active Directory Users and Computers, written in PowerShell 7 with an
[Avalonia](https://avaloniaui.net/) interface. It runs on **Windows and Linux**, and works with
**Samba AD** and **Windows Active Directory** domains alike.

!!! warning "OADUC will be included in HGPM"
    The consoles and the commands of OADUC come with the next version of
    [HGPM](https://jm2k69.github.io/PSGPOTools/en/), the module it is derived from: one module for the
    group policies and the objects of a domain. OADUC will then have a last version, 0.1.1, and will
    not be developed on its own any more.

    - Until then, nothing changes: OADUC 0.1.0 stays on the PowerShell Gallery and works as it is.
    - The names of the commands will change: `Get-OADUCObject` will be `Get-PSGPOObject`.
    - HGPM will not read the configuration of OADUC: its documentation will say how to copy the roles of
      the delegation and the DHCP servers.

!!! info "The first release: the foundation and the consoles"
    OADUC 0.1.0 has its foundation (lot 0): the access to the domain, its configuration,
    the logs, the audit log, the add-ons, the updates and the launcher; the consoles of the users
    and computers and of the password settings (lot 1); LAPS (lot 2); the permissions, the
    delegation of control and its roles (lot 3); the DNS of the domain, over LDAP (lot 4); the DHCP
    servers of Windows, Kea and ISC dhcpd (lot 5); Sites and Services and the Directory Editor (lot 6):
    see [the roadmap](#roadmap).

![The launcher](assets/screenshots/01-launcher.png)

## Derived from HGPM

OADUC is derived from [HGPM](https://jm2k69.github.io/PSGPOTools/en/) (PSGPOTools), a module of
the same author for Samba AD and Active Directory. Its foundation was copied from HGPM, renamed,
and changed for the objects of the directory: the file `NOTICE` of the module says what. Both are under the Apache License 2.0. Both can write their audit log on
the same share ([beside HGPM](features/audit-log.md#beside-hgpm)).

## What it brings

<div class="grid cards" markdown>

- **Users and Computers**

    The console of the domain, as Active Directory Users and Computers: the tree, the objects, the
    search, the properties; New, the accounts and their passwords (generated as long as their PSO
    asks), Move, Delete, Rename, the members of the groups, in the menus of a right-click.
    [Users and Computers](features/users-and-computers.md)

- **Password Settings**

    The fine-grained password policies (PSO) of the domain, as the Active Directory Administrative
    Center manages them: created, changed, applied and deleted, and the one a user or a group gets,
    and why, on Windows and Samba AD alike.
    [Password Settings](features/password-settings.md)

- **The launcher**

    `Start-OADUC`: a tile for each console of OADUC, in the language and the theme chosen for all
    of them: the users and computers, the password settings, the audit log.
    [The launcher](features/launcher.md)

- **Audit log**

    What the consoles and the commands changed in the domain, on by default: who, when, from
    where, on which object. Central on a share, a folder per tier, each line chained to the
    previous one and checked when read; filtered and exported to CSV.
    [Audit log](features/audit-log.md)

- **The directory of a domain**

    `Get-OADUCDirectory` reads the domain, its organizational units and containers as Active
    Directory Users and Computers shows them, with the rights of the account, over LDAP, from
    Windows and Linux.
    [First steps](getting-started/first-steps.md#read-the-domain)

- **The configuration of the domain**

    One configuration for every console of the domain, in its SYSVOL
    (`SYSVOL\<domain>\OADUC\Configuration.psd1`): only its administrators write it, and it is
    read as data, never run; changed in a window, the groups of Tier 1 that see only what they
    manage among its settings.
    [Configuration](reference/configuration.md#configuration-window)

- **Logs**

    The technical log of each computer, to find the cause of an error, and the log of the system
    (the event log of Windows, syslog/journald), for a SIEM.
    [The log of the system](features/audit-log.md#system-log)

- **Add-ons and updates**

    Modules beside OADUC that add to it (tag `OADUCAddOn`, contract 1: the logo of the windows, a
    check before each change, what they know of a change in the audit log), and the newer
    versions of the PowerShell Gallery said at import.
    [Add-ons](technical/add-ons.md)

</div>

## At a glance

| | |
|---|---|
| **Runs on** | Windows 10/11 and Server, Linux (Debian, Ubuntu, RHEL...), with PowerShell 7.4 or later |
| **Domains** | Samba AD and Active Directory (Windows Server domain controllers) |
| **Directory** | LDAP (System.DirectoryServices.Protocols), Kerberos; LDAPS with a password |
| **SYSVOL** | The UNC path on Windows; `smbclient` on Linux |
| **Audit log on a share** | The UNC path on Windows; `smbclient` and the Samba Python bindings on Linux |
| **Interface** | Avalonia 11, installed on the first opening of a window; in English and French |

## The roadmap { #roadmap }

| Lot | What | |
|---|---|---|
| 0 | The foundation: the platform, LDAP, SYSVOL, the configuration of the domain, the logs, the languages, the audit log, the add-ons, the updates, the launcher | this version |
| 1 | The console of the users and computers, as Active Directory Users and Computers (dsa.msc): the tree of the organizational units and containers, the objects, the search, their properties and actions | this version |
| 2 | LAPS: the passwords of Windows LAPS (encrypted ones too) and of legacy LAPS, in the properties of a computer | this version |
| 3 | The delegation by roles (RBAC): the Security page and its editor, the delegation of control, what an account manages, the roles of the domain and the console Delegation and Roles | this version |
| 4 | DNS, over LDAP: the DNS Manager, its zones and records read and written, their permissions, the delegation of the DNS | this version |
| 5 | DHCP: the DHCP console, the scopes, leases, reservations and options of Windows Server (MS-DHCPM), Kea (REST) and ISC dhcpd (OMAPI), the authorization of the servers | this version |
| 6 | Sites and Services, as dssite.msc: the sites, subnets, site links and their schedules, bridges, servers and connections; the Directory Editor, the equivalent of ADSI Edit: every naming context, its entries and their attributes | this version |

Each console comes as a tile of the launcher, and as a command.

## Where to start

1. [Install the module](getting-started/installation.md) and what it needs on your platform.
2. [Start the launcher](getting-started/first-steps.md) and read your domain.
3. Put the [audit log](features/audit-log.md) on a share, for every console of the domain.
