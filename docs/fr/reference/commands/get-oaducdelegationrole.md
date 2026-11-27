# Get-OADUCDelegationRole

The roles of the delegation of control of the domain: tasks and permissions under a name.

_L'aide de la commande, telle que `Get-Help Get-OADUCDelegationRole -Full` la donne (en anglais)._

## Syntaxe

```powershell
Get-OADUCDelegationRole [[-Name] <string[]>] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [<CommonParameters>]
Get-OADUCDelegationRole [[-Name] <string[]>] -Directory <OADUCDirectory> [<CommonParameters>]
```

## Description

The roles the configuration of the domain defines (Delegation.Roles of SYSVOL\<domain>\OADUC\Configuration.psd1, the same for every console of the domain): for each one its name, its description, its tasks (those of Get-OADUCDelegationTask) and its own permissions. Grant-OADUCDelegation -Role gives one to users or groups on containers; Get-OADUCRoleAssignment says who holds which role where.

## Paramètres

### -Name

Only these roles, by their name (wildcards).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String[]` | Non | 1 | Aucune | Non |

### -Directory

The domain (Get-OADUCDirectory, Import-OADUCDirectory), already read.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDirectory` | Oui | Nommé | Aucune | Non |

### -Server

Domain controller to read the domain from: its DNS name. By default, the domain of the computer.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -Credential

Account to read the domain with, instead of the current identity (Kerberos).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `PSCredential` | Non | Nommé | Aucune | Non |

### -UseSsl

LDAPS (port 636): the certificate of the server must be trusted by the system.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SwitchParameter` | Non | Nommé | Aucune | Non |

## Exemples

### Exemple 1

```powershell
Get-OADUCDelegationRole | Format-Table Name, Tasks, Description
```

## Sorties

- `OADUCDelegationRole`

## Voir aussi

- [New-OADUCDelegationRole](new-oaducdelegationrole.md)
- [Toutes les commandes](../commands.md)
