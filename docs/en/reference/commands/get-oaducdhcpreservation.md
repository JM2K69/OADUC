# Get-OADUCDhcpReservation

The reservations of a scope: the addresses a DHCP server keeps for a client, by its MAC address.

_The help of the command, as `Get-Help Get-OADUCDhcpReservation -Full` gives it._

## Syntax

```powershell
Get-OADUCDhcpReservation [[-IPAddress] <string[]>] -Scope <OADUCDhcpScope> [<CommonParameters>]
```

## Description

The reservations read from the server, by their address: the MAC address of the client, the name and the description, the clients answered (Windows: DHCP, BOOTP or both). Kea: the reservations of its subnet (hw-address). ISC dhcpd: the hosts with a fixed address in the network of the scope, those of dhcpd.conf and those OMAPI added (dhcpd.leases).

## Parameters

### -Scope

The scope (Get-OADUCDhcpScope).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDhcpScope` | Yes | Named | None | Yes |

### -IPAddress

Only these reservations, by their address; an error for each one the scope does not have.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String[]` | No | 1 | None | No |

## Examples

### Example 1

```powershell
Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpScope | Get-OADUCDhcpReservation
```

### Example 2

```powershell
$scope | Get-OADUCDhcpReservation 192.168.250.110
```

## Outputs

- `OADUCDhcpReservation`

## Related

- [Add-OADUCDhcpReservation](add-oaducdhcpreservation.md)
- [All the commands](../commands.md)
