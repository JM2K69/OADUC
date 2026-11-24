# Get-OADUCAuditLog

What the consoles and the commands changed in the domain: the audit log.

_L'aide de la commande, telle que `Get-Help Get-OADUCAuditLog -Full` la donne (en anglais)._

## Syntaxe

```powershell
Get-OADUCAuditLog [[-Path] <string>] [[-Domain] <string>] [[-Name] <string>] [[-Action] <string[]>] [[-Account] <string>] [[-After] <datetime>] [[-Before] <datetime>] [<CommonParameters>]
```

## Description

Each change the domain accepted, from the console or a command, is a line of the audit log: when, by which account, from which computer, on which domain controller, what and on what (an object of the directory, a container, the configuration). The log is in Audit.Path of the configuration of the domain (a share the administrators write, the same for every console); by default in the folder Audit of the data of the account. Newest first. Each entry is checked: Check says whether its line is chained to the previous one of its file, in the folder of its tier, in a file of its account.

## Paramètres

### -Path

Folder of the audit log; Audit.Path of the configuration by default.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | 1 | Aucune | Non |

### -Domain

Domain whose changes are listed; all of them by default.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | 2 | Aucune | Non |

### -Name

Name of an object (* and ? make a pattern): only its changes.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | 3 | Aucune | Non |

### -Action

Only these actions (SaveConfiguration, InitializeAuditShare, PurgeAuditLog); * and ? make a pattern.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String[]` | Non | 4 | Aucune | Non |

### -Account

Only the changes of this account (* and ? make a pattern).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | 5 | Aucune | Non |

### -After

Only the changes after this date.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `DateTime` | Non | 6 | Aucune | Non |

### -Before

Only the changes before this date.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `DateTime` | Non | 7 | Aucune | Non |

## Exemples

### Exemple 1

```powershell
Get-OADUCAuditLog -Path \\files\ad-audit -After (Get-Date).AddDays(-7) | Format-Table Time, Account, Action, Target
```

### Exemple 2

```powershell
Get-OADUCAuditLog -Action SaveConfiguration
```

## Sorties

- `OADUC.AuditEntry`

## Voir aussi

- [Toutes les commandes](../commands.md)
