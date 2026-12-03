# Remove-OADUCDhcpOption

Deletes an option of a DHCP server, of a scope or of a reservation: the clients get it from the level above.

_L'aide de la commande, telle que `Get-Help Remove-OADUCDhcpOption -Full` la donne (en anglais)._

## Syntaxe

```powershell
Remove-OADUCDhcpOption [-Option] <OADUCDhcpOption> [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

The deletion is asked to the add-ons of the domain, then made on the server and written to the audit log. ISC dhcpd: its options are those of dhcpd.conf, changed in the file.

## Paramètres

### -Option

The option (Get-OADUCDhcpOption).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpOption` | Oui | 1 | Aucune | Oui |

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
$scope | Get-OADUCDhcpOption -OptionId 15 | Remove-OADUCDhcpOption
```

## Voir aussi

- [Set-OADUCDhcpOption](set-oaducdhcpoption.md)
- [Toutes les commandes](../commands.md)
