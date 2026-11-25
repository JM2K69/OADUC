# File formats

The files OADUC reads and writes besides the directory: the configuration of the domain, the
settings of the user, the audit log, the technical log, the texts of the interface and the pinned
Avalonia runtime.

## The configuration of the domain

A PowerShell data file (`.psd1`) in the SYSVOL of the domain:
`\\<domain controller>\SYSVOL\<domain>\OADUC\Configuration.psd1`. It holds only the keys it
changes; `Resources/Configuration.psd1` of the module has every key, with its default and the
comment that describes it ([configuration reference](../reference/configuration.md)).

```text
Audit     Enabled, Path, Tiers (Tier1, Tier2), Readers, TierReaders (Tier1, Tier2), Purgers, RetentionMonths
Log       Level, RetentionDays, SystemLog
Console   MinimumVersion
View      ShowUnmanaged
AddOns    a table per add-on, by its name without OADUC. (Contoso for OADUC.Contoso)
```

Both files are read as data (`Import-PowerShellDataFile`), never run. The keys of the domain go
over the defaults, table by table. A configuration of the domain that cannot be read, holds a
wrong value, or needs a newer console (`Console.MinimumVersion`) is left out with a warning: the
defaults apply. A key this console does not know (a newer version of OADUC wrote it) is left out
with a warning, the others are used, and it is kept when the configuration is saved again.

When OADUC writes it (`Save-OADUCAddOnConfiguration`), the file is UTF-8 without BOM, its keys
sorted, its values tables, `$true` / `$false`, numbers, lists (`@('a', 'b')`) or texts in single
quotes. It is checked and read back before it replaces the file, and the change is a line of the
audit log (`SaveConfiguration`):

```powershell
# Configuration of OADUC for the domain hardenbox.labo, for every console of the domain:
# the settings changed from the defaults of the module (Get-OADUCConfiguration shows them all).
# Written by HARDENBOX\Administrator with the console; read as data.
@{
    AddOns = @{
        Contoso = @{
            Required = $true
        }
    }
    Audit = @{
        Path = '\\files.hardenbox.labo\ad-audit'
    }
}
```

Only the administrators of the domain write it: SYSVOL lets Authenticated Users read it.
[`Get-OADUCConfiguration`](../reference/commands/get-oaducconfiguration.md) says where it is, and
gives the values in use.

## The settings of the user

`settings.json`, in the folder of the configuration of the user: `%APPDATA%\OADUC\settings.json`
(Windows), `~/.config/OADUC/settings.json` (Linux). A JSON object, UTF-8:

```json
{
  "Theme": "Dark",
  "Language": "fr-FR"
}
```

| Key | What |
|---|---|
| `Theme` | `Dark` or `Light`: the theme chosen with the **Dark mode** / **Light mode** button of a window; without it, the theme of the system |
| `Language` | the language chosen in the list of the launcher: `Start-OADUC` starts on it next time |

A file that cannot be read is as no file. The settings are the user's own: those of the domain
are in its configuration. `OADUC_SETTINGS_PATH` gives another file (the tests set it).

## The audit log

One JSON line per change, appended only, UTF-8, each line ending with a line feed (LF).

| Where | File |
|---|---|
| the central log (`Audit.Path`) | `<tier>\<domain>-<yyyy-MM>-<account>-<computer>-oaduc.jsonl` |
| the changes imported (`Import-OADUCAuditLog`) | `<tier>\<domain>-<yyyy-MM>-<account>-<computer>-oaduc-imported.jsonl` |
| without `Audit.Path` | `Audit/<domain>-<yyyy-MM>.jsonl` in the data folder of the user |

The month is the one of the change, in UTC. In a name, each character other than a letter, a
digit, `.`, `-` or `_` is written `_` (`HARDENBOX\tiers1` is `HARDENBOX_tiers1`). `<tier>` is
`Tier0`, `Tier1`, `Tier2` or `Unassigned`. A file of the same name that the account cannot open
(someone else made it) is left as it is: the line goes to a file of a new name next to it,
`...-oaduc-<8 hexadecimal digits>.jsonl`, and a warning says so.

HGPM writes its audit log on the same share, in the same folders: its files end with `.jsonl`
without `-oaduc`, its lines are of the format `PSGPOTools.Audit/1`. Each one leaves out the lines
of the other.

A line, shown here on several lines (in the file it is one line):

```json
{
  "Seq": 2,
  "PrevHash": "F635782805E5D8EB93455A73A6C4E0084EDCA3FD3651E41F18FFDF4E4BD286C2",
  "Format": "OADUC.Audit/1",
  "Time": "2026-11-24T14:03:12.4567890Z",
  "Domain": "hardenbox.labo",
  "Server": "dc.hardenbox.labo",
  "Account": "HARDENBOX\\Administrator",
  "AccountSid": "S-1-5-21-1004336348-1177238915-682003330-500",
  "Computer": "ADMIN01",
  "Action": "SaveConfiguration",
  "Target": "\\\\dc.hardenbox.labo\\SYSVOL\\hardenbox.labo\\OADUC\\Configuration.psd1",
  "ObjectClass": null,
  "ObjectName": null,
  "Tier": "Tier0",
  "Details": { "Removed": false }
}
```

| Field | What |
|---|---|
| `Seq` | the number of the line in its file: 1, 2... |
| `PrevHash` | the SHA-256 of the previous line of its file (its UTF-8 bytes, without the line feed), in upper case hexadecimal; empty for the first line |
| `Format` | `OADUC.Audit/1` |
| `Time` | when, in UTC (ISO 8601) |
| `Domain` | the DNS name of the domain |
| `Server` | the domain controller the directory was read from; `null` for a directory in memory |
| `Account` | the account of the directory that made the change (`DOMAIN\name`); the user of the session when the directory has none |
| `AccountSid` | the SID of that account, read with its groups when there is a central log; `null` otherwise |
| `Computer` | the computer the change was made from |
| `Action` | what: an action of [the audit log](../features/audit-log.md#the-changes) (`SaveConfiguration`, `NewUser`, `MoveObject`, `AddGroupMember`...) |
| `Target` | on what: the distinguished name of an object, the path of the configuration, the folder of the log |
| `ObjectClass`, `ObjectName` | the class (`user`, `group`, `computer`, `contact`, `organizationalUnit`...) and the name of the object changed; `null` for another change |
| `Tier` | the tier of the account in the central log; `null` without a central log |
| `Details` | how: what the change set (`Removed` for the configuration, the groups of the roles for the share, the months archived for the retention, `UserAccountControl` before and after for an account, `From` and `To` for an object renamed or moved, the `Members` added or removed, the attributes of a new object, never a password), and what the add-ons add (their hook `AuditEntry`) |
| `ImportedBy`, `ImportedBySid`, `ImportedFrom` | only in the lines `Import-OADUCAuditLog` wrote: the account that imported the line, its SID, and the file it came from; such a line has no `AccountSid` |

`Seq` and `PrevHash` are first in the line. The first line of a file has `Seq` 1, and each line
after it the `Seq` of the previous one plus 1; a line after a line without `Seq` starts at 1
again. OADUC reads the last 64 KB of a file to find its last line, then appends the new line in
one write. The reader checks each line with the previous one, the folder and the owner of its
file: *Verified*, *Altered*, *Not chained*, *Tier differs*, *Owner differs*
([audit log](../features/audit-log.md)).

A change that cannot be written to the log waits in `audit-waiting.jsonl`, in the folder of the
technical log: one JSON line per change, with `Folder` (the folder of the log), `Name` (its file)
and `Line` (the line, not chained yet). The lines that wait are written first, with the next change.

**Export to CSV...** of the audit log window writes a CSV file, UTF-8, with the columns `Time` (UTC,
ISO 8601), `Domain`, `Server`, `Account`, `Computer`, `Action`, `Target`, `Tier`, `ObjectClass`,
`ObjectName`, `Check`, `ImportedBy` and `Details` (JSON).

The retention (`Invoke-OADUCAuditRetention`) puts the files of an old month in
`Archive\audit-oaduc-<yyyy-MM>.zip`, their folder in it.

## The technical log

| | |
|---|---|
| Where | `%LOCALAPPDATA%\OADUC\Logs` (Windows), `~/.local/share/OADUC/Logs` (Linux, `$XDG_DATA_HOME/OADUC/Logs` when it is set) |
| Files | `oaduc-<yyyy-MM-dd>.log`, the day in UTC; UTF-8, LF |
| What | `Log.Level`: `Error`, `Warning` (by default), `Information` (the commands that fail), `Verbose` (every command) |
| How long | `Log.RetentionDays` days (30): the first time the console writes there, it deletes the files older than that; 0 keeps them |

An entry is a line: the time in UTC to the millisecond, the level in upper case on 11 characters,
what wrote it (`LDAP`, `Launcher`, `Add-ons`, `Audit log`, the name of a command of the system...)
on 12 characters, then the message. Below it, indented by four spaces, its details (`Name: value`,
a line each), and for an error its exception and where it happened (`at` and the lines of its
script stack):

```text
2026-11-24T09:14:03.512Z ERROR       LDAP         LDAP connection to dc.hardenbox.labo:389 failed: The LDAP server is unavailable. The server cannot be reached: check the name (dc.hardenbox.labo), the DNS and that port 389 is open.
    Exception: System.Management.Automation.MethodInvocationException: The LDAP server is unavailable.
    at New-OADUCLdapConnection, .../OADUC.psm1: line ...
2026-11-24T09:15:40.077Z INFORMATION smbclient    Exit code 1.
    Command: smbclient //files.hardenbox.labo/ad-audit --use-kerberos=required -c ls
    Error: NT_STATUS_ACCESS_DENIED listing \*
```

The errors and the warnings also go to the log of the system (events 3000 and 2000).
`OADUC_LOG_PATH` gives another folder, `OADUC_DATA_PATH` another data folder (the tests set them).

## The texts of the interface { #the-texts-of-the-interface }

`Resources/Strings/<culture>.psd1`, one file per language (`fr-FR.psd1`): a PowerShell data file,
UTF-8, a table whose keys are the texts as the code and the XAML write them, in English, and whose
values are their translation. `{0}`, `{1}`... are the values a text receives, in the same place in
both.

```powershell
@{
    'Choose a console' = 'Choisissez une console'
    '{0} did not open: {1}' = '{0} ne s''est pas ouvert : {1}'
}
```

The languages of the interface are `en-US` and one per file. A culture takes its file, else the
file of its language (`fr-CA` takes `fr-FR.psd1`), else English. A text without translation shows
in English, never empty. A new file is a new language: in the list of the launcher, and in
[`Get-OADUCInterfaceLanguage -ListAvailable`](../reference/commands/get-oaducinterfacelanguage.md).
A test checks that each file translates every text of the code and of the XAML, with the same
values.

## AvaloniaPackages.json { #avaloniapackagesjson }

`Resources/AvaloniaPackages.json` pins the Avalonia runtime of the windows: the NuGet packages it
is made from, and each file of the runtime of each platform.

```json
{
  "Source": "nuget.org flat container; Sha512 = SHA-512 of the .nupkg (base64), ...",
  "Packages": [
    {
      "Id": "Avalonia",
      "Version": "11.2.3",
      "Assets": "Managed",
      "Rids": ["win-x64", "win-arm64", "linux-x64", "linux-arm64", "osx"],
      "Sha512": "PhyaJ4WI1AggsCMHYrFuwTjJqUs3bU2lBp7GudG61HLytHrx0m9NoVBzYOZr4TDts7HaBXh0hj8am03TrM55EQ=="
    }
  ],
  "Files": {
    "win-x64": {
      "Avalonia.Base.dll": "0A26167EE7870E6070E7255D9F08BE9FD6CC58CB04554DCCDB07357F2B8E29C8"
    }
  }
}
```

| Key | What |
|---|---|
| `Packages` | the 21 packages: `Id` and `Version`, `Rids` the runtimes that need it, `Sha512` the SHA-512 of the `.nupkg` in Base64 |
| `Assets` | what is taken from a package: `Managed` its assemblies (`lib/net8.0`, else `net6.0`, `net5.0` or `netstandard2.0`), `Native` its libraries of the runtime (`runtimes/<rid>/native`), `Both` |
| `Files` | for each runtime (`win-x64`, `win-arm64`, `linux-x64`, `linux-arm64`, `osx`), each file of the runtime and its SHA-256 in hexadecimal |

A package whose SHA-512 differs is not extracted. A runtime is loaded only when each of its files
has its SHA-256, with no other library (`.dll`, `.so`, `.dylib`) next to them.
`CI/Update-AvaloniaFiles.ps1` writes `Files` again after a change of the packages. The folder of
an installed runtime has a `packages.json`: the `Id`, `Version` and `Sha512` of the packages it was
made from.
