# Get-OADUCDhcpScope

The scopes of a DHCP server: the IPv4 networks it gives addresses in.

_The help of the command, as `Get-Help Get-OADUCDhcpScope -Full` gives it._

## Syntax

```powershell
Get-OADUCDhcpScope [[-ScopeId] <string[]>] -DhcpServer <OADUCDhcpServer> [<CommonParameters>]
```

## Description

The scopes read from the server, by their network: the network and its mask, the name and the description, the state (an inactive scope of Windows gives no address), the range of the addresses it gives and those it excludes, the lease duration. Kea: its subnets (the id of each one, SubnetId), the gaps between their pools as exclusions. ISC dhcpd: the subnets of dhcpd.conf and their ranges.

## Parameters

### -DhcpServer

The DHCP server (Get-OADUCDhcpServer).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDhcpServer` | Yes | Named | None | Yes |

### -ScopeId

Only these scopes, by their network (192.168.250.0); an error for each one the server does not have.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String[]` | No | 1 | None | No |

## Examples

### Example 1

```powershell
Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpScope
```

### Example 2

```powershell
Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpScope 192.168.250.0
```

### Example 3

```powershell
Get-OADUCDhcpServer | Get-OADUCDhcpScope | Format-Table Server, ScopeId, Name, StartRange, EndRange, State
```

## Outputs

- `OADUCDhcpScope`

## Related

- [New-OADUCDhcpScope](new-oaducdhcpscope.md)
- [Set-OADUCDhcpScope](set-oaducdhcpscope.md)
- [All the commands](../commands.md)
