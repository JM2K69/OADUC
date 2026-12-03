# Get-OADUCDhcpOption

The options a DHCP server gives its clients: of the server (every scope), of a scope, of a reservation.

_The help of the command, as `Get-Help Get-OADUCDhcpOption -Full` gives it._

## Syntax

```powershell
Get-OADUCDhcpOption [-DhcpServer] <OADUCDhcpServer> [-OptionId <int[]>] [<CommonParameters>]
Get-OADUCDhcpOption [-Scope] <OADUCDhcpScope> [-OptionId <int[]>] [<CommonParameters>]
Get-OADUCDhcpOption [-Reservation] <OADUCDhcpReservation> [-OptionId <int[]>] [<CommonParameters>]
```

## Description

The options set at one level, by their code: their name as the DHCP console of Windows gives it (Router, DNS Servers, DNS Domain Name...), their type and values. A client gets those of its reservation, then of its scope, then of the server. The lease duration is a property of the scope (Get-OADUCDhcpScope), not an option here. Kea: the option-data of the global configuration, of a subnet, of a reservation. ISC dhcpd: the option statements of dhcpd.conf.

## Parameters

### -DhcpServer

The options of the server (Get-OADUCDhcpServer).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDhcpServer` | Yes | 1 | None | Yes |

### -Scope

The options of a scope (Get-OADUCDhcpScope).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDhcpScope` | Yes | 1 | None | Yes |

### -Reservation

The options of a reservation (Get-OADUCDhcpReservation).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDhcpReservation` | Yes | 1 | None | Yes |

### -OptionId

Only these options, by their code: 3 (Router), 6 (DNS Servers), 15 (DNS Domain Name).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `Int32[]` | No | Named | None | No |

## Examples

### Example 1

```powershell
Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpOption
```

### Example 2

```powershell
$scope | Get-OADUCDhcpOption -OptionId 3, 6
```

## Outputs

- `OADUCDhcpOption`

## Related

- [Set-OADUCDhcpOption](set-oaducdhcpoption.md)
- [All the commands](../commands.md)
