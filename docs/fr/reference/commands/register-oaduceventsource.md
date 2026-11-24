# Register-OADUCEventSource

Registers the event source OADUC in the Windows event log of this computer, once.

_L'aide de la commande, telle que `Get-Help Register-OADUCEventSource -Full` la donne (en anglais)._

## Syntaxe

```powershell
Register-OADUCEventSource [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

The consoles send each change of the audit log and each error of their technical log to the log of the system (Log.SystemLog of the configuration), for a SIEM: on Windows, the Application event log, source OADUC, an event ID per action. Only an administrator creates an event source: run Register-OADUCEventSource once per computer, in PowerShell run as an administrator (a deployment script, a GPO startup script). Until then, the consoles of the computer write nothing to the event log, and say so in their technical log.

On Linux there is nothing to register: the consoles send their events to syslog/journald with logger (tag oaduc), as any account may.

## Paramètres

### -WhatIf

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SwitchParameter` | Non | Nommé | Aucune | Non |

### -Confirm

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SwitchParameter` | Non | Nommé | Aucune | Non |

## Exemples

### Exemple 1

```powershell
Register-OADUCEventSource
```

### Exemple 2

```powershell
# The events of OADUC, newest first
Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'OADUC' } -MaxEvents 20
```

## Sorties

- `OADUC.EventSource`

## Voir aussi

- [Invoke-OADUCAuditRetention](invoke-oaducauditretention.md)
- [Toutes les commandes](../commands.md)
