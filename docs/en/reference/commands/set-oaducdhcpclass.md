# Set-OADUCDhcpClass

Changes a user or vendor class of a DHCP server of Windows: its description, its data.

_The help of the command, as `Get-Help Set-OADUCDhcpClass -Full` gives it._

## Syntax

```powershell
Set-OADUCDhcpClass [-Class] <OADUCDhcpClass> [-Description <string>] [-Data <string>] [-DataHex <string>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

As "Define User Classes > Edit" of the DHCP console of Windows. Its name and its kind stay: to change them, add another class. The change is asked to the add-ons of the domain, written to the server and to the audit log.

## Parameters

### -Class

The class (Get-OADUCDhcpClass).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDhcpClass` | Yes | 1 | None | Yes |

### -Description

Its new description.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | Named | None | No |

### -Data

What the clients send, as text (ASCII).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | Named | None | No |

### -DataHex

What the clients send, in hexadecimal.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | Named | None | No |

### -PassThru

Gives the class written.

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
$server | Get-OADUCDhcpClass -Name 'IP Phones' | Set-OADUCDhcpClass -Description 'The phones of the sites'
```

## Outputs

- `OADUCDhcpClass`

## Related

- [Get-OADUCDhcpClass](get-oaducdhcpclass.md)
- [All the commands](../commands.md)
