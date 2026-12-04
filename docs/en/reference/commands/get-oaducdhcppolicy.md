# Get-OADUCDhcpPolicy

Gets the policies of a DHCP server or of a scope.

_The help of the command, as `Get-Help Get-OADUCDhcpPolicy -Full` gives it._

## Syntax

```powershell
Get-OADUCDhcpPolicy [-DhcpServer] <OADUCDhcpServer> [-Name <string[]>] [<CommonParameters>]
Get-OADUCDhcpPolicy [-Scope] <OADUCDhcpScope> [-Name <string[]>] [<CommonParameters>]
```

## Description

As the Policies of the DHCP console of Windows show them: the clients the conditions of a policy choose (their vendor or user class, MAC address, client identifier, name, relay agent) get its options, and in a scope the addresses of its ranges. By their processing order. Kea: its client classes, as policies; ISC dhcpd: its classes of dhcpd.conf, read only.

## Parameters

### -DhcpServer

The policies of the server, for every scope (Get-OADUCDhcpServer).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDhcpServer` | Yes | 1 | None | Yes |

### -Scope

The policies of a scope (Get-OADUCDhcpScope).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDhcpScope` | Yes | 1 | None | Yes |

### -Name

Only the policies of these names (wildcards accepted).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String[]` | No | Named | None | No |

## Examples

### Example 1

```powershell
Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpPolicy
```

### Example 2

```powershell
$scope | Get-OADUCDhcpPolicy -Name Phones | Get-OADUCDhcpOption
```

## Outputs

- `OADUCDhcpPolicy`

## Related

- [New-OADUCDhcpPolicy](new-oaducdhcppolicy.md)
- [All the commands](../commands.md)
