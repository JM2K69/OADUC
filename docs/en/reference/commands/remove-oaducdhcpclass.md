# Remove-OADUCDhcpClass

Deletes a user or vendor class of a DHCP server of Windows.

_The help of the command, as `Get-Help Remove-OADUCDhcpClass -Full` gives it._

## Syntax

```powershell
Remove-OADUCDhcpClass [-Class] <OADUCDhcpClass> [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

As "Define User Classes > Remove" of the DHCP console of Windows. A class the conditions of a policy name is refused: change the policy first. The deletion is asked to the add-ons of the domain, made on the server and written to the audit log.

## Parameters

### -Class

The class (Get-OADUCDhcpClass).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDhcpClass` | Yes | 1 | None | Yes |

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
$server | Get-OADUCDhcpClass -Name 'IP Phones' | Remove-OADUCDhcpClass
```

## Related

- [Add-OADUCDhcpClass](add-oaducdhcpclass.md)
- [All the commands](../commands.md)
