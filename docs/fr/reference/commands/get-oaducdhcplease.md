# Get-OADUCDhcpLease

The leases of a scope: the addresses a DHCP server gave, to which client, until when.

_L'aide de la commande, telle que `Get-Help Get-OADUCDhcpLease -Full` la donne (en anglais)._

## Syntaxe

```powershell
Get-OADUCDhcpLease [-Scope] <OADUCDhcpScope> [-State <string[]>] [<CommonParameters>]
```

## Description

The leases read from the server, by their address: the MAC address and the host name of the client, the state (Active, Expired, Declined: a client found the address in use), when it ends; and the reservations no client holds yet (Reserved), as the DHCP console of Windows lists them. Kea: with its hook lease_cmds. ISC dhcpd: dhcpd.leases, the last record of an address.

## Paramètres

### -Scope

The scope (Get-OADUCDhcpScope).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpScope` | Oui | 1 | Aucune | Oui |

### -State

Only the leases in these states: Active, Expired, Declined, Reserved.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String[]` | Non | Nommé | Aucune | Non |

## Exemples

### Exemple 1

```powershell
Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpScope | Get-OADUCDhcpLease -State Active
```

## Sorties

- `OADUCDhcpLease`

## Voir aussi

- [Remove-OADUCDhcpLease](remove-oaducdhcplease.md)
- [Add-OADUCDhcpReservation](add-oaducdhcpreservation.md)
- [Toutes les commandes](../commands.md)
