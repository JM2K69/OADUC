# Add-OADUCDhcpClass

Adds a user or a vendor class to a DHCP server of Windows.

_L'aide de la commande, telle que `Get-Help Add-OADUCDhcpClass -Full` la donne (en anglais)._

## Syntaxe

```powershell
Add-OADUCDhcpClass [-DhcpServer] <OADUCDhcpServer> -Name <string> -Type <string> -Data <string> [-Description <string>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
Add-OADUCDhcpClass [-DhcpServer] <OADUCDhcpServer> -Name <string> -Type <string> -DataHex <string> [-Description <string>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

As "Define User Classes > Add" of the DHCP console of Windows: its name, and what the clients of the class send (their option 77, or 60 for a vendor class), as text or in hexadecimal. The class is checked, asked to the add-ons of the domain, written to the server and to the audit log. Kea and ISC dhcpd have no classes of their own: their policies test what the clients send.

## Paramètres

### -DhcpServer

The server (Get-OADUCDhcpServer).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpServer` | Oui | 1 | Aucune | Oui |

### -Name

Its name.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Oui | Nommé | Aucune | Non |

### -Type

User or Vendor.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Oui | Nommé | Aucune | Non |

### -Data

What the clients send, as text (ASCII): MSFT 5.0.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Oui | Nommé | Aucune | Non |

### -DataHex

What the clients send, in hexadecimal: 4d-53-46-54.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Oui | Nommé | Aucune | Non |

### -Description

What it is for.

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
$server | Add-OADUCDhcpClass -Name 'IP Phones' -Type Vendor -Data 'Cisco Systems, Inc. IP Phone'
```

## Sorties

- `OADUCDhcpClass`

## Voir aussi

- [Get-OADUCDhcpClass](get-oaducdhcpclass.md)
- [Toutes les commandes](../commands.md)
