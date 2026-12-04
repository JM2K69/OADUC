# Get-OADUCDhcpOption

The options a DHCP server gives its clients: of the server (every scope), of a scope, of a reservation, of a policy.

_The help of the command, as `Get-Help Get-OADUCDhcpOption -Full` gives it._

## Syntax

```powershell
Get-OADUCDhcpOption [-DhcpServer] <OADUCDhcpServer> [-OptionId <int[]>] [-PolicyName <string>] [-VendorClass <string>] [-UserClass <string>] [<CommonParameters>]
Get-OADUCDhcpOption [-Scope] <OADUCDhcpScope> [-OptionId <int[]>] [-PolicyName <string>] [-VendorClass <string>] [-UserClass <string>] [<CommonParameters>]
Get-OADUCDhcpOption [-Reservation] <OADUCDhcpReservation> [-OptionId <int[]>] [-PolicyName <string>] [-VendorClass <string>] [-UserClass <string>] [<CommonParameters>]
Get-OADUCDhcpOption [-Policy] <OADUCDhcpPolicy> [-OptionId <int[]>] [-PolicyName <string>] [-VendorClass <string>] [-UserClass <string>] [<CommonParameters>]
```

## Description

The options set at one level, by their code: their name as the DHCP console of Windows gives it (Router, DNS Servers, DNS Domain Name...), their type and values. A client gets those of its reservation, then of its scope, then of the server. The lease duration is a property of the scope (Get-OADUCDhcpScope), not an option here. Kea: the option-data of the global configuration, of a subnet, of a reservation. ISC dhcpd: the option statements of dhcpd.conf. All the options of the level are given, those of its policies and of the user and vendor classes (Windows) too, as the DHCP console of Windows lists them: -PolicyName, -VendorClass and -UserClass choose among them ('' for none).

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

### -Policy

The options of a policy (Get-OADUCDhcpPolicy).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDhcpPolicy` | Yes | 1 | None | Yes |

### -OptionId

Only these options, by their code: 3 (Router), 6 (DNS Servers), 15 (DNS Domain Name).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `Int32[]` | No | Named | None | No |

### -PolicyName

Only the options of this policy; '': those given to every client.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | Named | None | No |

### -VendorClass

Only the options of this vendor class (Windows); '': the standard options.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | Named | None | No |

### -UserClass

Only the options of this user class (Windows); '': those of no user class.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | Named | None | No |

## Examples

### Example 1

```powershell
Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Get-OADUCDhcpOption
```

### Example 2

```powershell
$scope | Get-OADUCDhcpOption -OptionId 3, 6
```

### Example 3

```powershell
$scope | Get-OADUCDhcpPolicy -Name Phones | Get-OADUCDhcpOption
```

## Outputs

- `OADUCDhcpOption`

## Related

- [Set-OADUCDhcpOption](set-oaducdhcpoption.md)
- [All the commands](../commands.md)
