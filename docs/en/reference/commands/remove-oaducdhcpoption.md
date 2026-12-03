# Remove-OADUCDhcpOption

Deletes an option of a DHCP server, of a scope or of a reservation: the clients get it from the level above.

_The help of the command, as `Get-Help Remove-OADUCDhcpOption -Full` gives it._

## Syntax

```powershell
Remove-OADUCDhcpOption [-Option] <OADUCDhcpOption> [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

The deletion is asked to the add-ons of the domain, then made on the server and written to the audit log. ISC dhcpd: its options are those of dhcpd.conf, changed in the file.

## Parameters

### -Option

The option (Get-OADUCDhcpOption).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDhcpOption` | Yes | 1 | None | Yes |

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
$scope | Get-OADUCDhcpOption -OptionId 15 | Remove-OADUCDhcpOption
```

## Related

- [Set-OADUCDhcpOption](set-oaducdhcpoption.md)
- [All the commands](../commands.md)
