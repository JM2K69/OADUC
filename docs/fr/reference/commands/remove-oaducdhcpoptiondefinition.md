# Remove-OADUCDhcpOptionDefinition

Deletes the definition of an option its administrator made, and its values.

_L'aide de la commande, telle que `Get-Help Remove-OADUCDhcpOptionDefinition -Full` la donne (en anglais)._

## Syntaxe

```powershell
Remove-OADUCDhcpOptionDefinition [-Definition] <OADUCDhcpOptionDefinition> [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

As "Set Predefined Options > Delete" of the DHCP console of Windows: the values given to the option go with it, at every level. A standard option is not deleted. The deletion is asked to the add-ons of the domain, made on the server and written to the audit log.

## Paramètres

### -Definition

The definition (Get-OADUCDhcpOptionDefinition -Custom).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpOptionDefinition` | Oui | 1 | Aucune | Oui |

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
$server | Get-OADUCDhcpOptionDefinition -OptionId 252 | Remove-OADUCDhcpOptionDefinition
```

## Voir aussi

- [Add-OADUCDhcpOptionDefinition](add-oaducdhcpoptiondefinition.md)
- [Toutes les commandes](../commands.md)
