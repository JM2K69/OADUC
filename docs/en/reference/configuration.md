# Configuration reference

Every setting, with its default, as `OADUC/Resources/Configuration.psd1` of the module has it. The
configuration of the domain, `SYSVOL\<domain>\OADUC\Configuration.psd1` on the domain controller the
domain is read from ([SYSVOL](../technical/sysvol.md)), holds only those it changes: the same for
every console of the domain, written by the administrators of the domain only. There is no
configuration of the user. `Get-OADUCConfiguration` shows where it is and the values in use.

Both files are read as data (`Import-PowerShellDataFile`), never run. A configuration of the domain
that cannot be read, holds a wrong value or needs a newer console (`Console.MinimumVersion`) is
reported and left out: the defaults apply.

## The window of the configuration { #configuration-window }

The tile **Configuration** of the [launcher](../features/launcher.md), or `Show-OADUCConfiguration`,
shows the configuration of the domain: each setting with its value, its default and where the value
comes from (**Set for the domain**, or **Default**). The setting selected has its description and
its value in a check box, a list of its values or a text:

- **Add groups...** chooses groups of the domain for a setting that holds names of groups (the
  tiers of the audit log, `View.HideUnmanagedFor`), added to the names already there;
- **Set the value** keeps the value, once the whole configuration is checked: a wrong value is said
  under the list, not kept;
- **Use the default** takes the setting out of the configuration of the domain;
- **Save** writes the file in SYSVOL. Closing with changes not saved asks once more.

Only the administrators of the domain save it; the other accounts see it. The roles
(`Delegation.Roles`, defined by the console [Delegation and Roles](../features/delegation.md)) and
the settings of the add-ons are not listed, and are kept as they are. The consoles open take the
configuration saved when they read the domain again (**Refresh**).

![The configuration of the domain](../assets/screenshots/43-configuration.png)

## Audit

The [audit log](../features/audit-log.md): each change the consoles and the commands make in the
domain, one line, appended only and chained to the previous one.

| Setting | Default | |
|---|---|---|
| `Audit.Enabled` | `$true` | the changes are written to the audit log; `$false`: they are not (the changes are still made) |
| `Audit.Path` | empty | the central audit log, the same for every console: a share of a file server (`\\server\ad-audit`), not SYSVOL, prepared by `Initialize-OADUCAuditShare`; empty: the folder `Audit` of the data of the account (`%LOCALAPPDATA%\OADUC\Audit`, `~/.local/share/OADUC/Audit`), which only its console sees |
| `Audit.Tiers.Tier1` | empty | groups of Tier 1, separated by commas: they write in the folder `Tier1` of the central log and read the changes of their tier |
| `Audit.Tiers.Tier2` | empty | groups of Tier 2: the folder `Tier2` |
| `Audit.Readers` | empty | groups that read every tier without writing (auditors) |
| `Audit.TierReaders.Tier1`, `Audit.TierReaders.Tier2` | empty | groups that read the folder of one tier only, without writing, never the one of Tier 0: an auditor of a tier, the account of a service that must not read Tier 0 |
| `Audit.Purgers` | empty | groups that run the retention (`Invoke-OADUCAuditRetention`): they read every tier, delete the files of the old months and write the archives, without being administrators of the domain (the group of a gMSA) |
| `Audit.RetentionMonths` | `13` | months the central log keeps: `Invoke-OADUCAuditRetention` archives the older ones in `Archive`, then deletes their files; `0` keeps everything |

Tier 0 is the administrators of the domain (Domain Admins, Enterprise Admins, Administrators): they
write in the folder `Tier0` and read every tier. An account in no tier writes in `Unassigned`.
`Audit.Path` is a full path: a share (`\\server\share`, `//server/share` on Linux too) or a folder
of the computer. The share of the audit log of HGPM can be used: OADUC writes files of its own
(`...-oaduc.jsonl`).

The groups are names of the domain (`sAMAccountName`, with or without `DOMAIN\`), or SIDs (with or
without `*`); a [well-known account](well-known-accounts.md) the domain names in another language is
found by its RID. A name holds none of `" ; | = + * ? < >`. A name the domain does not know stops
`Initialize-OADUCAuditShare`, rather than miss a role in the permissions; for the tier of an account,
it is left out with a warning.

## Log

| Setting | Default | |
|---|---|---|
| `Log.Level` | `Warning` | what the technical log of each console keeps (`%LOCALAPPDATA%\OADUC\Logs`, `~/.local/share/OADUC/Logs`, a file `oaduc-<yyyy-MM-dd>.log` per day): `Error`, `Warning`, `Information` (the commands that fail), `Verbose` (every command) |
| `Log.RetentionDays` | `30` | days the files of the technical log are kept; `0` keeps them |
| `Log.SystemLog` | `$true` | the changes of the audit log and the errors sent to the log of the system, for a SIEM: the Windows event log (Application, source OADUC, registered by `Register-OADUCEventSource`) or syslog/journald (tag `oaduc`) |

## Console

| Setting | Default | |
|---|---|---|
| `Console.MinimumVersion` | empty | version of OADUC a console needs at least (`0.2.0`): an older console does not use the configuration of the domain, the defaults apply; empty: every version |

A setting a console does not know (a newer version of OADUC added it) is left out with a warning,
the others are used, and it is kept when the configuration is written again. Update every console
first, then set `Console.MinimumVersion`.

## View

| Setting | Default | |
|---|---|---|
| `View.ShowUnmanaged` | `$true` | every account sees the whole domain, as Active Directory Users and Computers: what it does not manage (its delegations) is greyed, read only; `$false`: it sees only what it manages |
| `View.HideUnmanagedFor` | empty | groups whose members see only what they manage, the rest of the domain hidden, even when the other accounts see it greyed (Tier 1, the groups the roles are delegated to), separated by commas |

The console of the users and computers reads them for an account that is not an administrator of
the domain: what it manages is read from the permissions (see
[What the account manages](../features/users-and-computers.md#what-the-account-manages)). The domain
controller refuses anyway what the account may not change. An account that sees the rest greyed can
hide it itself, with **What I manage** in the header of the console; for a member of a group of
`View.HideUnmanagedFor`, or every account with `View.ShowUnmanaged = $false`, it is pressed and
cannot be released. The groups are names of the domain, as those of the audit log; a group the
domain does not know is left out. An administrator of the domain always sees it all.

```powershell
View = @{
    HideUnmanagedFor = 'AD-Tier1-Admins, GG-Paris-Helpdesk'
}
```

## Password

The passwords OADUC generates: `New-OADUCPassword`, and the reset of a password and the new accounts
of the console. Each one meets the complexity of a domain and has at least the minimum length of its
password policy, whatever these settings say.

| Setting | Default | |
|---|---|---|
| `Password.Kind` | `Password` | what is generated: `Password`, random characters, or `Passphrase`, words of the language of the interface (English or French) capitalized, separated by dashes, with a digit at the end |
| `Password.Length` | `16` | characters of a password, from 8 to 256; the minimum length of the domain when it asks more |
| `Password.Words` | `6` | words of a passphrase, from 3 to 20, each of a list of 2048 (11 bits a word) |
| `Password.Symbols` | `$true` | a password holds symbols (`!#%&*+-=?@_`), not only letters and digits |
| `Password.ExcludeAmbiguous` | `$true` | the characters that look alike are left out: `0` and `O`, `1`, `l` and `I` |

## Delegation

| Setting | Default | |
|---|---|---|
| `Delegation.Roles` | `@()` | the roles of the domain: a table for each one, its `Name`, its `Description`, its `Tasks` (the names of `Get-OADUCDelegationTask`) and its `Permissions` (as `Add-OADUCObjectPermission` describes them, without `principal`: the account is the one the role is granted to) |

The console [Delegation and Roles](../features/delegation.md) and `New-`, `Set-` and
`Remove-OADUCDelegationRole` write them (an administrator of the domain), the other settings as they
are; `Grant-OADUCDelegation -Role` grants them. A role has a name no other role has, a task or a
permission at least.

```powershell
Delegation = @{
    Roles = @(
        @{ Name = 'Helpdesk'; Description = 'Passwords and unlocking'; Tasks = @('ResetUserPasswords', 'UnlockUsers')
           Permissions = @(@{ rights = 'ReadProperty', 'WriteProperty'; objectType = 'telephoneNumber'; appliesTo = 'Descendants'; inheritedObjectType = 'user' }) }
        @{ Name = 'Workstation technicians'; Tasks = @('ManageComputers', 'ReadLapsPasswords', 'ExpireLapsPasswords') }
    )
}
```

## Dhcp

| Setting | Default | |
|---|---|---|
| `Dhcp.Servers` | `@()` | the DHCP servers of Kea and ISC dhcpd of the domain, a table for each one: its `Name` (shown by the consoles) and its `Kind`, `Kea` (its `Uri`, the address of the REST API of its control agent, and its `UserName` when the API asks one) or `Isc` (its `Host` and `Port` for OMAPI, 7911 by default, the `KeyName` of its key of OMAPI, the `ConfigurationPath` of its `dhcpd.conf` and the `LeasesPath` of its `dhcpd.leases`, on a share the consoles read) |

The DHCP servers of Windows are not there: they are those authorized in the domain. The secrets never
are: the console of the [DHCP](../features/dhcp.md) asks the password of the API of Kea and the secret
of the key of OMAPI, `Get-OADUCDhcpServer` takes them (`-KeaCredential`, `-OmapiKey`), kept for the
session only; a setting OADUC does not know is refused. `Register-OADUCDhcpServer` and
`Unregister-OADUCDhcpServer` write them (an administrator of the domain), the other settings as they
are.

```powershell
Dhcp = @{
    Servers = @(
        @{ Name = 'Kea Lyon'; Kind = 'Kea'; Uri = 'http://kea1.corp.contoso.com:8000/'; UserName = 'kea-api' }
        @{ Name = 'ISC Lille'; Kind = 'Isc'; Host = 'isc1.corp.contoso.com'; KeyName = 'omapi_key'
           ConfigurationPath = '\\isc1\dhcp\dhcpd.conf'; LeasesPath = '\\isc1\dhcp\dhcpd.leases' }
    )
}
```

## AddOns

The settings of the [add-ons](../technical/add-ons.md) for the domain: a table per add-on, named
after it without `OADUC.` (`Contoso` for `OADUC.Contoso`), letters and digits. OADUC keeps them as
they are and each add-on checks its own: `Get-OADUCAddOnConfiguration` reads them,
`Save-OADUCAddOnConfiguration` writes them (an administrator of the domain), the other settings as
they are.

```powershell
AddOns = @{
    Contoso = @{ Ticket = $true }
}
```

## Example

```powershell
# \\dc.hardenbox.labo\SYSVOL\hardenbox.labo\OADUC\Configuration.psd1
@{
    Audit = @{
        Path = '\\files.hardenbox.labo\ad-audit'
        Tiers = @{
            Tier1 = 'AD-Tier1-Admins'
            Tier2 = 'AD-Tier2-Helpdesk, AD-Tier2-Workstations'
        }
        Readers = 'AD-Auditors'
        RetentionMonths = 24
    }
    Log = @{
        Level = 'Information'
    }
}
```
