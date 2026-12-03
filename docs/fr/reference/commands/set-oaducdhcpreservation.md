# Set-OADUCDhcpReservation

Changes a reservation of a scope: its address, MAC address, name, description or type.

_L'aide de la commande, telle que `Get-Help Set-OADUCDhcpReservation -Full` la donne (en anglais)._

## Syntaxe

```powershell
Set-OADUCDhcpReservation [-Reservation] <OADUCDhcpReservation> [-IPAddress <string>] [-ClientId <string>] [-Name <string>] [-Description <string>] [-Type <string>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

Only what is given changes. The reservation changed is checked, asked to the add-ons of the domain, written to the server and to the audit log (with what it was). Windows: a new address, MAC address or type deletes the reservation and adds it again, a new name or description changes its client. ISC dhcpd: its host is deleted and created again over OMAPI.

## Paramètres

### -Reservation

The reservation (Get-OADUCDhcpReservation).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpReservation` | Oui | 1 | Aucune | Oui |

### -IPAddress

Its new address.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -ClientId

Its new MAC address.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -Name

Its new name.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -Description

Its new description.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -Type

The clients it answers: Dhcp, Bootp or Both (Windows).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -PassThru

Gives the reservation changed.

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
$scope | Get-OADUCDhcpReservation 192.168.250.110 | Set-OADUCDhcpReservation -ClientId 00-15-5d-00-fa-11
```

## Sorties

- `OADUCDhcpReservation`

## Voir aussi

- [Get-OADUCDhcpReservation](get-oaducdhcpreservation.md)
- [Toutes les commandes](../commands.md)
