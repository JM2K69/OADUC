# Get-OADUCAuditLog

What the consoles and the commands changed in the domain: the audit log.

_The help of the command, as `Get-Help Get-OADUCAuditLog -Full` gives it._

## Syntax

```powershell
Get-OADUCAuditLog [[-Path] <string>] [[-Domain] <string>] [[-Name] <string>] [[-Action] <string[]>] [[-Account] <string>] [[-After] <datetime>] [[-Before] <datetime>] [<CommonParameters>]
```

## Description

Each change the domain accepted, from the console or a command, is a line of the audit log: when, by which account, from which computer, on which domain controller, what and on what (an object of the directory, a container, the configuration). The log is in Audit.Path of the configuration of the domain (a share the administrators write, the same for every console); by default in the folder Audit of the data of the account. Newest first. Each entry is checked: Check says whether its line is chained to the previous one of its file, in the folder of its tier, in a file of its account.

## Parameters

### -Path

Folder of the audit log; Audit.Path of the configuration by default.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | 1 | None | No |

### -Domain

Domain whose changes are listed; all of them by default.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | 2 | None | No |

### -Name

Name of an object (* and ? make a pattern): only its changes.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | 3 | None | No |

### -Action

Only these actions (SaveConfiguration, InitializeAuditShare, PurgeAuditLog); * and ? make a pattern.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String[]` | No | 4 | None | No |

### -Account

Only the changes of this account (* and ? make a pattern).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | 5 | None | No |

### -After

Only the changes after this date.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `DateTime` | No | 6 | None | No |

### -Before

Only the changes before this date.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `DateTime` | No | 7 | None | No |

## Examples

### Example 1

```powershell
Get-OADUCAuditLog -Path \\files\ad-audit -After (Get-Date).AddDays(-7) | Format-Table Time, Account, Action, Target
```

### Example 2

```powershell
Get-OADUCAuditLog -Action SaveConfiguration
```

## Outputs

- `OADUC.AuditEntry`

## Related

- [All the commands](../commands.md)
