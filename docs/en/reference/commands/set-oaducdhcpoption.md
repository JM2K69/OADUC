# Set-OADUCDhcpOption

Sets an option a DHCP server gives its clients: of the server, of a scope, of a reservation, of a policy; for the clients of a user or vendor class (Windows).

_The help of the command, as `Get-Help Set-OADUCDhcpOption -Full` gives it._

## Syntax

```powershell
Set-OADUCDhcpOption [-OptionId] <int> [-Value] <string[]> -DhcpServer <OADUCDhcpServer> [-VendorClass <string>] [-UserClass <string>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
Set-OADUCDhcpOption [-OptionId] <int> [-Value] <string[]> -Scope <OADUCDhcpScope> [-VendorClass <string>] [-UserClass <string>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
Set-OADUCDhcpOption [-OptionId] <int> [-Value] <string[]> -Reservation <OADUCDhcpReservation> [-VendorClass <string>] [-UserClass <string>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
Set-OADUCDhcpOption [-OptionId] <int> [-Value] <string[]> -Policy <OADUCDhcpPolicy> [-VendorClass <string>] [-UserClass <string>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

The values are checked as the server defines the option (addresses for Router or DNS Servers, a number for a number, true or false, bytes in hexadecimal, the fields of a record), the change asked to the add-ons of the domain, written to the server and to the audit log. The values given replace those the option had there. Windows: the option must be defined on the server (the standard options are; Add-OADUCDhcpOptionDefinition defines others). Kea: the configuration written (config-write); the options of a policy are those of its client class. The lease duration is changed with Set-OADUCDhcpScope -LeaseDuration, that of a policy with Set-OADUCDhcpPolicy -LeaseDuration. ISC dhcpd: its options are those of dhcpd.conf, changed in the file.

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

### -Policy

An option of a policy, given to the clients its conditions choose (Get-OADUCDhcpPolicy).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDhcpPolicy` | Yes | Named | None | Yes |

### -OptionId

The code of the option: 3 (Router), 6 (DNS Servers), 15 (DNS Domain Name), 42 (NTP Servers)...

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `Int32` | Yes | 1 | `0` | No |

### -Value

Its values: several addresses for the options that take a list; the fields of a record separated by commas.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String[]` | Yes | 2 | None | No |

### -VendorClass

Windows: an option of this vendor class (Microsoft Windows 2000 Options...), given to its clients.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | Named | None | No |

### -UserClass

Windows: given only to the clients of this user class.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | Named | None | No |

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

### Example 3

```powershell
$scope | Get-OADUCDhcpPolicy -Name Phones | Set-OADUCDhcpOption -OptionId 66 -Value tftp.contoso.com
```

### Example 4

```powershell
$server | Set-OADUCDhcpOption -OptionId 1 -Value 1 -VendorClass 'Microsoft Windows 2000 Options'
```

## Outputs

- `OADUCDhcpOption`

## Related

- [Remove-OADUCDhcpOption](remove-oaducdhcpoption.md)
- [All the commands](../commands.md)
