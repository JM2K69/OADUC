# Get-OADUCDhcpOption

The options a DHCP server gives its clients: of the server (every scope), of a scope, of a reservation.

_L'aide de la commande, telle que `Get-Help Get-OADUCDhcpOption -Full` la donne (en anglais)._

## Syntaxe

```powershell
Get-OADUCDhcpOption [-DhcpServer] <OADUCDhcpServer> [-OptionId <int[]>] [<CommonParameters>]
Get-OADUCDhcpOption [-Scope] <OADUCDhcpScope> [-OptionId <int[]>] [<CommonParameters>]
Get-OADUCDhcpOption [-Reservation] <OADUCDhcpReservation> [-OptionId <int[]>] [<CommonParameters>]
```

## Description

The options set at one level, by their code: their name as the DHCP console of Windows gives it (Router, DNS Servers, DNS Domain Name...), their type and values. A client gets those of its reservation, then of its scope, then of the server. The lease duration is a property of the scope (Get-OADUCDhcpScope), not an option here. Kea: the option-data of the global configuration, of a subnet, of a reservation. ISC dhcpd: the option statements of dhcpd.conf.

## Paramètres

### -DhcpServer

The options of the server (Get-OADUCDhcpServer).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpServer` | Oui | 1 | Aucune | Oui |

### -Scope

The options of a scope (Get-OADUCDhcpScope).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpScope` | Oui | 1 | Aucune | Oui |

### -Reservation

The options of a reservation (Get-OADUCDhcpReservation).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpReservation` | Oui | 1 | Aucune | Oui |

### -OptionId

Only these options, by their code: 3 (Router), 6 (DNS Servers), 15 (DNS Domain Name).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `Int32[]` | Non | Nommé | Aucune | Non |

## Exemples

### Exemple 1

```powershell
Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpOption
```

### Exemple 2

```powershell
$scope | Get-OADUCDhcpOption -OptionId 3, 6
```

## Sorties

- `OADUCDhcpOption`

## Voir aussi

- [Set-OADUCDhcpOption](set-oaducdhcpoption.md)
- [Toutes les commandes](../commands.md)
