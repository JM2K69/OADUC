# Remove-OADUCDhcpClass

Deletes a user or vendor class of a DHCP server of Windows.

_L'aide de la commande, telle que `Get-Help Remove-OADUCDhcpClass -Full` la donne (en anglais)._

## Syntaxe

```powershell
Remove-OADUCDhcpClass [-Class] <OADUCDhcpClass> [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

As "Define User Classes > Remove" of the DHCP console of Windows. A class the conditions of a policy name is refused: change the policy first. The deletion is asked to the add-ons of the domain, made on the server and written to the audit log.

## Paramètres

### -Class

The class (Get-OADUCDhcpClass).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpClass` | Oui | 1 | Aucune | Oui |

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
$server | Get-OADUCDhcpClass -Name 'IP Phones' | Remove-OADUCDhcpClass
```

## Voir aussi

- [Add-OADUCDhcpClass](add-oaducdhcpclass.md)
- [Toutes les commandes](../commands.md)
