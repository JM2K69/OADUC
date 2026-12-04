# Set-OADUCDhcpOptionDefinition

Changes the definition of an option: its name, its description, its default value.

_The help of the command, as `Get-Help Set-OADUCDhcpOptionDefinition -Full` gives it._

## Syntax

```powershell
Set-OADUCDhcpOptionDefinition [-Definition] <OADUCDhcpOptionDefinition> [-Name <string>] [-Description <string>] [-DefaultValue <string[]>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

As "Set Predefined Options > Edit" of the DHCP console of Windows. The code, the type and the vendor class stay: to change them, delete the definition and define it again. A standard option keeps its name; on Kea and ISC dhcpd it does not change at all. The change is asked to the add-ons of the domain, written to the server and to the audit log.

## Parameters

### -Definition

The definition (Get-OADUCDhcpOptionDefinition).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDhcpOptionDefinition` | Yes | 1 | None | Yes |

### -Name

Its new name.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | Named | None | No |

### -Description

Its new description.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | Named | None | No |

### -DefaultValue

Windows: its new default value.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String[]` | No | Named | None | No |

### -PassThru

Gives the definition written.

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
$server | Get-OADUCDhcpOptionDefinition -OptionId 252 | Set-OADUCDhcpOptionDefinition -Description 'Proxy of the sites'
```

## Outputs

- `OADUCDhcpOptionDefinition`

## Related

- [Get-OADUCDhcpOptionDefinition](get-oaducdhcpoptiondefinition.md)
- [All the commands](../commands.md)
