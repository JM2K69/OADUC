# Set-OADUCDhcpClass

Changes a user or vendor class of a DHCP server of Windows: its description, its data.

_L'aide de la commande, telle que `Get-Help Set-OADUCDhcpClass -Full` la donne (en anglais)._

## Syntaxe

```powershell
Set-OADUCDhcpClass [-Class] <OADUCDhcpClass> [-Description <string>] [-Data <string>] [-DataHex <string>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

As "Define User Classes > Edit" of the DHCP console of Windows. Its name and its kind stay: to change them, add another class. The change is asked to the add-ons of the domain, written to the server and to the audit log.

## Paramètres

### -Class

The class (Get-OADUCDhcpClass).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpClass` | Oui | 1 | Aucune | Oui |

### -Description

Its new description.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -Data

What the clients send, as text (ASCII).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -DataHex

What the clients send, in hexadecimal.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -PassThru

Gives the class written.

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
$server | Get-OADUCDhcpClass -Name 'IP Phones' | Set-OADUCDhcpClass -Description 'The phones of the sites'
```

## Sorties

- `OADUCDhcpClass`

## Voir aussi

- [Get-OADUCDhcpClass](get-oaducdhcpclass.md)
- [Toutes les commandes](../commands.md)
