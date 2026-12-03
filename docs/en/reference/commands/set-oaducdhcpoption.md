# Set-OADUCDhcpOption

Sets an option a DHCP server gives its clients: of the server, of a scope, of a reservation.

_The help of the command, as `Get-Help Set-OADUCDhcpOption -Full` gives it._

## Syntax

```powershell
Set-OADUCDhcpOption [-OptionId] <int> [-Value] <string[]> -DhcpServer <OADUCDhcpServer> [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
Set-OADUCDhcpOption [-OptionId] <int> [-Value] <string[]> -Scope <OADUCDhcpScope> [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
Set-OADUCDhcpOption [-OptionId] <int> [-Value] <string[]> -Reservation <OADUCDhcpReservation> [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

The values are checked as the option wants them (addresses for Router or DNS Servers, a number for a number), the change asked to the add-ons of the domain, written to the server and to the audit log. The values given replace those the option had at this level. Windows: the option must be defined on the server (the standard options are). Kea: the options it names (OADUC knows their names), the configuration written (config-write). The lease duration is changed with Set-OADUCDhcpScope -LeaseDuration. ISC dhcpd: its options are those of dhcpd.conf, changed in the file.

## Parameters

### -DhcpServer

An option of the server, for every scope (Get-OADUCDhcpServer).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDhcpServer` | Yes | Named | None | Yes |

### -Scope

An option of a scope (Get-OADUCDhcpScope).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDhcpScope` | Yes | Named | None | Yes |

### -Reservation

An option of a reservation (Get-OADUCDhcpReservation).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDhcpReservation` | Yes | Named | None | Yes |

### -OptionId

The code of the option: 3 (Router), 6 (DNS Servers), 15 (DNS Domain Name), 42 (NTP Servers)...

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `Int32` | Yes | 1 | `0` | No |

### -Value

Its values: several addresses for the options that take a list.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String[]` | Yes | 2 | None | No |

### -PassThru

Gives the option set.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `SwitchParameter` | No | Named | None | No |

### -WhatIf

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `SwitchParameter` | No | Named | None | No |

### -Confirm

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `SwitchParameter` | No | Named | None | No |

## Examples

### Example 1

```powershell
$scope | Set-OADUCDhcpOption -OptionId 6 -Value 10.0.0.10, 10.0.0.11
```

### Example 2

```powershell
Get-OADUCDhcpServer -ComputerName dhcp1.contoso.com | Set-OADUCDhcpOption -OptionId 15 -Value corp.contoso.com
```

## Outputs

- `OADUCDhcpOption`

## Related

- [Remove-OADUCDhcpOption](remove-oaducdhcpoption.md)
- [All the commands](../commands.md)
