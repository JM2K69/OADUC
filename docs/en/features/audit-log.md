# Audit log

`Show-OADUCAuditLog` (or the **Audit Log** tile of `Start-OADUC`) shows the audit log of OADUC:
each change the domain accepted, from a console or a command, newest first. Who, when, from which
computer, on which domain controller, what and on which object. It needs no right on the domain:
only the read of the folder of the log.

```powershell
Show-OADUCAuditLog
Show-OADUCAuditLog -Path \\files\ad-audit                    # another folder
Show-OADUCAuditLog -Server dc.hardenbox.labo -Language fr-FR
```

![The audit log](../assets/screenshots/03-audit-log.png)

## The changes { #the-changes }

| Column | |
|---|---|
| **Time** | when, in the time of the computer (the log keeps UTC) |
| **Account** | the account of the directory that made the change |
| **Action** | what, by its name: *Configuration saved*, *Share of the audit log prepared*... |
| **Object** | the object changed, else the target: a distinguished name, the configuration, the share |
| **Type** | the class of the object: user, group, computer, organizational unit... |
| **Tier** | the folder of the central log it is in: Tier 0, 1, 2, Unassigned |
| **Check** | whether the change is the one its account wrote: *Verified*, *Altered*, *Tier differs*, *Owner differs*, *Not chained* ([below](#a-log-you-can-trust)) |
| **Computer**, **Domain** | from where, on which domain |

- **The period**: the last 24 hours, 7 days, 30 days (at first) or everything.
- **The domain** and **the action**: those the log holds.
- **The search** reads every text of a change, its details included: each word must be found
  (`administrator configuration`).
- **The details** of the selected change: everything the log keeps of it, as the domain
  controller, the target, the check of its line and why, who imported it, and its details (the
  groups of the roles of a share prepared, the months archived...). An
  [add-on](../technical/add-ons.md) can add what it knows of a change to its details.
- **Export to CSV...**: the changes shown, as they are filtered, the time in UTC (ISO 8601), the
  details as JSON.

![The details of a change](../assets/screenshots/04-audit-log-details.png)

The actions of the foundation, then those of the [users and computers](users-and-computers.md),
from the console or its commands:

| Action | Shown as | Written by |
|---|---|---|
| `SaveConfiguration` | Configuration saved | the configuration of the domain written (`Save-OADUCAddOnConfiguration`) |
| `InitializeAuditShare` | Share of the audit log prepared | `Initialize-OADUCAuditShare` |
| `PurgeAuditLog` | Old months of the audit log archived | `Invoke-OADUCAuditRetention` |
| `EnableAccount`, `DisableAccount` | Account enabled, Account disabled | Enable Account, Disable Account; `Enable-OADUCAccount`, `Disable-OADUCAccount` |
| `UnlockAccount` | Account unlocked | Reset Password, the account unlocked; `Unlock-OADUCAccount` |
| `ResetPassword` | Password reset | Reset Password; `Set-OADUCAccountPassword`; never the password |
| `NewUser`, `NewGroup`, `NewComputer`, `NewContact`, `NewOrganizationalUnit` | User created, Group created, Computer created, Contact created, Organizational unit created | New; `New-OADUCUser`, `New-OADUCGroup`... |
| `RenameObject`, `MoveObject`, `RemoveObject` | Object renamed, Object moved, Object deleted | Rename, Move, Delete; `Rename-OADUCObject`, `Move-OADUCObject`, `Remove-OADUCObject` |
| `SetDeletionProtection` | Protection from accidental deletion changed | Delete of an object protected; `Set-OADUCObject` |
| `AddGroupMember`, `RemoveGroupMember` | Members added to a group, Members removed from a group | Add to a group, Members, Member Of; `Add-OADUCGroupMember`, `Remove-OADUCGroupMember` |
| `NewPasswordPolicy`, `SetPasswordPolicy`, `RemovePasswordPolicy` | Password policy created, Password policy changed, Password policy deleted | the fine-grained password policies (PSO): `New-`, `Set-`, `Remove-OADUCFineGrainedPasswordPolicy`, `Add-`, `Remove-OADUCFineGrainedPasswordPolicySubject`; what changed, the subjects added and removed |
| `ReadLapsPassword`, `SetLapsPasswordExpiration` | LAPS password read, LAPS password expiration changed | `Get-OADUCLapsPassword` (a read that gives a password, never the password), `Set-OADUCLapsPasswordExpiration` |
| `AddPermission`, `RemovePermission`, `SetOwner`, `SetInheritance` | Permission added, Permission removed, Owner changed, Inheritance of the permissions changed | `Add-OADUCObjectPermission`, `Remove-OADUCObjectPermission` (the account and the entry in SDDL), `Set-OADUCObjectOwner` (the owner before and after), `Disable-OADUCObjectInheritance`, `Enable-OADUCObjectInheritance` |

## Where the log is { #where-the-log-is }

The folder is `Audit.Path` of the [configuration of the domain](../reference/configuration.md): the
window reads the domain once shown (`-Server`, else the domain of the computer). Without a domain,
or when the configuration sets no folder, it is the folder `Audit` of the data of the account
(`%LOCALAPPDATA%\OADUC\Audit` on Windows, `~/.local/share/OADUC/Audit` on Linux), which only its
consoles write: the subtitle of the window says so. **Browse...** and **Refresh** read another
folder, or the same one again.

The log is **on by default**: `Audit.Enabled = $false` in the configuration of the domain stops it,
the changes still made.

[`Get-OADUCAuditLog`](../reference/commands/get-oaducauditlog.md) gives the same changes to a
script. Without `-Path`, it reads `Audit.Path` of the configuration of the last domain read in the
session (`Get-OADUCDirectory`), else the folder of the account.

```powershell
$null = Get-OADUCDirectory -Server dc.hardenbox.labo
Get-OADUCAuditLog -After (Get-Date).AddDays(-7) | Format-Table Time, Account, Action, Target, Tier, Check
Get-OADUCAuditLog -Path \\files\ad-audit -Action PurgeAuditLog, InitializeAuditShare -Account '*admin*'
```

## The central log, a folder per tier { #central-log }

A log the consoles share is on **a share of a file server**, `Audit.Path` of the configuration of
the domain. Not SYSVOL: it is copied to every domain controller (DFSR), the log would grow on each
of them, and two domain controllers adding to the same file would lose lines; Samba does not copy
SYSVOL at all.

The share has a folder per tier, and the permissions of the roles:

| Folder | Writes there (its own file) | Reads it |
|---|---|---|
| `Tier0` | Domain Admins | Tier 0, the readers |
| `Tier1` | the groups of `Audit.Tiers.Tier1` | Tier 1, Tier 0, the readers, the readers of Tier 1 |
| `Tier2` | the groups of `Audit.Tiers.Tier2` | Tier 2, Tier 0, the readers, the readers of Tier 2 |
| `Unassigned` | a user of the domain in no tier (Domain Users, not the computers) | Tier 0, the readers |
| `Archive` | the retention (`Audit.Purgers`) | Tier 0, the readers |
| the share itself | nobody | listed by the groups of the tiers, the readers and the readers of a tier; any other account only goes through it, to `Unassigned` |

- Each account adds its changes to **its own file**:
  `<tier>\<domain>-<yyyy-MM>-<account>-<computer>-oaduc.jsonl`. No two consoles write the same
  file. Its owner **only appends** to it: it neither writes over it, deletes it nor changes its
  permissions; nobody but the administrators does.
- **Tier 0 reads every tier**, an account of Tier 1 or Tier 2 the changes of its tier only, the
  readers (`Audit.Readers`, the auditors) everything, without writing. The window shows what the
  account can read, and the tier of each change.
- **The readers of a tier** (`Audit.TierReaders.Tier1`, `Audit.TierReaders.Tier2`) read the folder
  of their tier only, without writing, never the one of Tier 0: an auditor of a tier, or the
  account of a service that must not read what Tier 0 does.
- The tier of an account is read in its groups when the domain is read: an administrator of the
  domain (Domain Admins, Enterprise Admins, Administrators) is Tier 0, then the groups of
  `Audit.Tiers`; an account in none of them is Unassigned.

### 1. The share

Make the share first, on a Windows file server or a Samba server that keeps the permissions of
Windows (NT ACLs). Its share permissions let the authenticated users change files and the
administrators do everything: the permissions that `Initialize-OADUCAuditShare` writes on its
folders decide. The share of the audit log of HGPM can be used as it is
([beside HGPM](#beside-hgpm)); the scripts of HGPM that make one are on
[its audit log page](https://jm2k69.github.io/PSGPOTools/en/features/audit-log/).

On a Windows file server, as an administrator:

```powershell
New-Item -ItemType Directory -Path D:\Shares\ad-audit
New-SmbShare -Name ad-audit -Path D:\Shares\ad-audit -FullAccess 'BUILTIN\Administrators' -ChangeAccess 'NT AUTHORITY\Authenticated Users'
```

### 2. The roles, in the configuration of the domain

In `Configuration.psd1` of the domain, the settings it changes only:

```powershell
@{
    Audit = @{
        Path = '\\files.contoso.com\ad-audit'
        Tiers = @{ Tier1 = 'AD-Tier1-Admins'; Tier2 = 'AD-Tier2-Admins' }
        Readers = 'AD-Auditors'
        TierReaders = @{ Tier1 = 'AD-Tier1-Readers'; Tier2 = 'AD-Tier2-Readers' }
        Purgers = 'AD-Audit-Purgers'
    }
}
```

The groups are names of groups of the domain, separated by commas. The file is
`SYSVOL\<domain>\OADUC\Configuration.psd1` on the PDC emulator, where the consoles read it (Samba
does not copy SYSVOL between domain controllers). OADUC has no window for it yet: an administrator
of the domain writes the file, which is read as data. `Get-OADUCConfiguration` gives its path, and
says in `Problem` why a configuration is left out (a wrong value: the defaults apply).

=== "Windows"

    ```powershell
    $path = (Get-OADUCConfiguration -Directory (Get-OADUCDirectory)).DomainPath   # \\<PDC>\SYSVOL\<domain>\OADUC\Configuration.psd1
    New-Item -ItemType Directory -Path (Split-Path $path) -Force | Out-Null
    Copy-Item .\Configuration.psd1 $path
    ```

=== "Linux"

    With the Kerberos ticket of an administrator of the domain:

    ```bash
    smbclient //dc.hardenbox.labo/sysvol --use-kerberos=required -c 'mkdir hardenbox.labo\OADUC; put Configuration.psd1 hardenbox.labo\OADUC\Configuration.psd1'
    ```

### 3. The folders and their permissions

`Initialize-OADUCAuditShare` makes the folders of the tiers and adds their permissions from the
roles to those already there (protected: nothing is inherited from the share; the same entry is not
doubled). Run it as an account that can change the permissions of the share, and again each time
the groups of the roles change: the files are kept, the new groups added; the permissions of a
group taken out of the configuration stay, to remove by hand. A
group of the configuration that is not found in the domain stops it: the permissions would miss a
role. On Linux it needs the Samba Python bindings and a Kerberos ticket.

```powershell
Initialize-OADUCAuditShare -WhatIf
Initialize-OADUCAuditShare                                   # Audit.Path of the configuration
Initialize-OADUCAuditShare -Path //files.contoso.com/ad-audit -Server dc.contoso.com    # Linux
```

It gives each folder with its writers, its readers and its permissions (SDDL), and writes itself to
the log (*Share of the audit log prepared*).

### 4. The logs of the consoles, moved into it

The changes the consoles wrote before, in the folder `Audit` of the data of their account:

```powershell
Import-OADUCAuditLog -Path "$env:LOCALAPPDATA\OADUC\Audit" -WhatIf      # Windows
Import-OADUCAuditLog -Path ~/.local/share/OADUC/Audit -Remove           # Linux
```

Each change goes to a file of its account, computer and month, in the folder of the tier of its
account (`...-oaduc-imported.jsonl`, owned by the account that imports); a change already there is
not written twice, and `-Remove` deletes the files read. Only the changes of the domain read are
imported: those of another domain are left with a warning, and their files kept. Run it as an
account that writes every tier: an administrator of the domain.

## Beside HGPM { #beside-hgpm }

The share of the audit log of [HGPM](https://jm2k69.github.io/PSGPOTools/en/features/audit-log/)
can be the one of OADUC: its folders are the same (`Tier0`, `Tier1`, `Tier2`, `Unassigned`,
`Archive`).

- OADUC writes **files of its own** beside those of HGPM (`...-oaduc.jsonl`), and its lines have a
  format of their own (`"Format":"OADUC.Audit/1"`; `PSGPOTools.Audit/1` for HGPM). Each reads its
  own lines and leaves those of the other.
- Each **retention** archives its own files only: `Invoke-OADUCAuditRetention` the files of
  OADUC (their first line is an entry of OADUC, else their name ends with `-oaduc`), in
  `Archive\audit-oaduc-<yyyy-MM>.zip`; the retention of HGPM its files, in
  `Archive\audit-<yyyy-MM>.zip`. Each follows the `Audit.RetentionMonths` of its own
  configuration: plan both.
- The **permissions** come from the configuration of each: OADUC has its own
  (`SYSVOL\<domain>\OADUC\Configuration.psd1`). `Initialize-OADUCAuditShare` adds its permissions
  to those of the folders already there, and `Initialize-PSGPOAuditShare` does the same: the
  approvers of the workflow of HGPM keep writing in `Tier0`, whichever runs last, and the same entry
  is not doubled.
- In the log of the system, the actions of both have the same event IDs, under their own source
  (**OADUC**, **HGPM**).

## A log you can trust { #a-log-you-can-trust }

The log is evidence: a technician must not change what it did, nor write in the name of another.

- **Append only**: the owner of a file has `FILE_APPEND_DATA`, not `FILE_WRITE_DATA`
  (`0x12019d`). Windows appends at the end of the file whatever the writer asks; Samba refuses to
  open it to write (`smbclient put`, `del`: *access denied*), but lets a handle opened to append
  write anywhere in it. On Linux, OADUC appends with the Python bindings of Samba (Kerberos, SMB
  signing required), not `smbclient get` and `put`: the owner cannot write the file.
- **Chained lines**: each line starts with `Seq` (1, 2...) and `PrevHash`, the SHA-256 of the
  previous line of its file. A line changed or removed in the middle breaks the chain: the next
  line is *Altered*.
- **Checked when read**: the **Check** column says *Verified* when the line follows the previous
  one, its tier is the folder of its file (*Tier differs* otherwise: a line of Tier 0 written in
  the folder of Tier 1), and its file belongs to its account (`AccountSid`, *Owner differs*
  otherwise), or to the account that imported it. A line without `Seq` is *Not chained*: it is
  not checked.
- **Nothing lost**: the change goes to the [log of the system](#system-log) first, then to the
  share. A share that cannot be reached keeps the change in `audit-waiting.jsonl`, in the folder of
  the [technical log](#technical-log), written with the next change (a warning says how many
  wait).
- **A file of its name someone else made** (a technician of the same tier can create a file in its
  folder): the change goes to a file of a new name next to it, and a warning says so.
- `Initialize-OADUCAuditShare` makes the files already on the share append-only too (Samba does not
  pass the permissions of a folder to its files; Windows does).

The chain shows a line changed, not a whole file rewritten with a new chain: the Samba limit above
needs a deliberate tool. The log of the system, sent to a SIEM, keeps a copy of each change out of
reach of the technicians.

## Retention and archives { #retention }

The log keeps `Audit.RetentionMonths` months (13 by default; `0` keeps everything): this month and
the ones before it. `Invoke-OADUCAuditRetention` puts the files of OADUC of an older month,
from every tier, in `Archive\audit-oaduc-<yyyy-MM>.zip` (their folder in it), checks the archive
holds them, then deletes them (the files of HGPM are left to its own retention); a month already archived gets the files written since. The archives are kept: delete
them, or copy them away, as the policy of your company says. The folder `Archive` is read by
Tier 0 and the readers. The retention is written to the log itself (*Old months of the audit log
archived*).

```powershell
Invoke-OADUCAuditRetention -WhatIf
Invoke-OADUCAuditRetention -Path \\files\ad-audit -RetentionMonths 24
```

Only the administrators of the domain and the purgers delete files of the share. Plan it as a
purger, not as an administrator: put a dedicated account in a group of `Audit.Purgers`, then run
`Initialize-OADUCAuditShare` again. The purgers read every tier, delete the files of the old
months and write the archives, with no other right in the domain.

=== "Windows (a gMSA)"

    A group managed service account: Windows keeps its password, the task stores none.

    ```powershell
    # Once, as an administrator of the domain (the KDS root key exists already when gMSAs are used)
    New-ADServiceAccount -Name oaduc-purge -DNSHostName oaduc-purge.contoso.com -PrincipalsAllowedToRetrieveManagedPassword 'ADMIN-SERVER$'
    Add-ADGroupMember -Identity 'AD-Audit-Purgers' -Members 'oaduc-purge$'   # Audit.Purgers = 'AD-Audit-Purgers'
    Install-ADServiceAccount oaduc-purge                                      # on ADMIN-SERVER

    # Each month, as the gMSA: -LogonType Password with no password, Windows gets it
    $action = New-ScheduledTaskAction -Execute 'pwsh.exe' -Argument '-NoProfile -Command "Import-Module OADUC; Invoke-OADUCAuditRetention"'
    $principal = New-ScheduledTaskPrincipal -UserId 'CONTOSO\oaduc-purge$' -LogonType Password
    Register-ScheduledTask -TaskName 'OADUC audit retention' -Action $action -Principal $principal -Trigger (New-ScheduledTaskTrigger -Weekly -WeeksInterval 4 -DaysOfWeek Sunday -At 3am)
    ```

=== "Linux (a keytab)"

    A dedicated account of the domain, in a group of `Audit.Purgers`; its keytab readable by the
    account that runs the retention only.

    ```bash
    # Once, on a domain controller of Samba, as root
    samba-tool user add oaduc-purge --random-password
    samba-tool group addmembers AD-Audit-Purgers oaduc-purge
    samba-tool domain exportkeytab /root/oaduc-purge.keytab --principal=oaduc-purge
    # Copied to the computer of the retention, for the account oaduc only
    sudo install -o oaduc -g oaduc -m 600 oaduc-purge.keytab /etc/oaduc/oaduc-purge.keytab

    # Each month
    echo '0 3 1 * * oaduc kinit -k -t /etc/oaduc/oaduc-purge.keytab oaduc-purge && pwsh -NoProfile -Command "Import-Module OADUC; Invoke-OADUCAuditRetention -Server dc.contoso.com"' | sudo tee /etc/cron.d/oaduc-audit-retention
    ```

## The log of the system, for a SIEM { #system-log }

With `Log.SystemLog` (on by default), each change of the audit log and each error of the technical
log also goes to the log of the system, where a SIEM collects it:

| | Windows | Linux |
|---|---|---|
| Where | the event log **Application**, source **OADUC** | syslog / journald, tag **oaduc** (`logger`) |
| A change | Information, the event ID of its action | `user.notice`, `[<event ID>]` |
| A warning, an error | Warning 2000, Error 3000 | `user.warning`, `user.err` |
| Once per computer | `Register-OADUCEventSource`, as an administrator | nothing |

Until the source is registered, the consoles of a Windows computer write nothing to the event log.

The message says what, by whom, from where and on what, then the entry of the audit log as JSON:

```text
OADUC audit: InitializeAuditShare by HARDENBOX\Administrator from ADMIN01 on hardenbox.labo: \\files.hardenbox.labo\ad-audit
{"Format":"OADUC.Audit/1","Time":"2026-11-20T15:44:02.4170000Z","Domain":"hardenbox.labo",...}
```

| Event ID | Action |
|---|---|
| 1050 | NewPasswordPolicy |
| 1051 | SetPasswordPolicy |
| 1052 | RemovePasswordPolicy |
| 1060 | SaveConfiguration |
| 1062 | InitializeAuditShare |
| 1064 | PurgeAuditLog |
| 1101 | EnableAccount |
| 1102 | DisableAccount |
| 1103 | UnlockAccount |
| 1104 | ResetPassword |
| 1111 | NewUser |
| 1112 | NewGroup |
| 1113 | NewComputer |
| 1114 | NewContact |
| 1115 | NewOrganizationalUnit |
| 1121 | RenameObject |
| 1122 | MoveObject |
| 1123 | RemoveObject |
| 1124 | SetDeletionProtection |
| 1131 | AddGroupMember |
| 1132 | RemoveGroupMember |
| 1141 | ReadLapsPassword |
| 1142 | SetLapsPasswordExpiration |
| 1151 | AddPermission |
| 1152 | RemovePermission |
| 1153 | SetOwner |
| 1154 | SetInheritance |
| 2000, 3000 | a warning, an error |

```powershell
Register-OADUCEventSource                                                # Windows, once, as an administrator
Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'OADUC' } -MaxEvents 20
```

```bash
journalctl -t oaduc --since today                                        # Linux
```

## The technical log { #technical-log }

What goes wrong where a console runs, to find the cause afterwards: the errors of LDAP, of
SYSVOL, of the windows, and the commands of the system (`smbclient`, `python3`, `klist`) that fail,
with the command, its exit code and what it wrote. It is the log of the computer and of its user,
not of the domain:

| | |
|---|---|
| Where | `%LOCALAPPDATA%\OADUC\Logs` (Windows), `~/.local/share/OADUC/Logs` (Linux) |
| Files | `oaduc-<yyyy-MM-dd>.log`, an entry per line, its details indented below it |
| What | `Log.Level`: `Error`, `Warning` (by default), `Information` (the commands that fail), `Verbose` (every command) |
| How long | `Log.RetentionDays` days (30), deleted when a console first writes there |

```text
2026-11-20T09:14:03.512Z ERROR       LDAP         LDAP connection to dc.hardenbox.labo:389 failed: ...
    Exception: System.DirectoryServices.Protocols.LdapException: The LDAP server is unavailable.
2026-11-20T09:15:40.077Z INFORMATION smbclient    Exit code 1.
    Command: smbclient //files.hardenbox.labo/ad-audit --use-kerberos=required -c ls
    Error: NT_STATUS_ACCESS_DENIED listing \*
```

To find a problem: `Log.Level = 'Verbose'` in the configuration of the domain, the problem again,
then the file of the day.
