# Remove-OADUCDelegationRole

Deletes a role of the delegation of control of the domain.

_L'aide de la commande, telle que `Get-Help Remove-OADUCDelegationRole -Full` la donne (en anglais)._

## Syntaxe

```powershell
Remove-OADUCDelegationRole [-Name] <string> [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-WhatIf] [-Confirm] [<CommonParameters>]
Remove-OADUCDelegationRole [-Name] <string> -Directory <OADUCDirectory> [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

The role is removed from the configuration of the domain (Delegation.Roles). The containers it was granted on keep their entries: take them back first with Revoke-OADUCDelegation -Role, where Get-OADUCRoleAssignment finds it.

Only the administrators of the domain write its configuration; its other settings are kept. -WhatIf says what would be written.

## Paramètres

### -Name

The role, by its name.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Oui | 1 | Aucune | Oui |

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
Remove-OADUCDelegationRole -Name 'Phone book' -WhatIf
```

## Voir aussi

- [Get-OADUCDelegationRole](get-oaducdelegationrole.md)
- [Toutes les commandes](../commands.md)
