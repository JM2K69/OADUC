# Unregister-OADUCDhcpServer

Takes a Kea or ISC dhcpd server out of the DHCP servers of a domain.

_The help of the command, as `Get-Help Unregister-OADUCDhcpServer -Full` gives it._

## Syntax

```powershell
Unregister-OADUCDhcpServer [-Name] <string> [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-WhatIf] [-Confirm] [<CommonParameters>]
Unregister-OADUCDhcpServer [-Name] <string> -Directory <OADUCDirectory> [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

The server is removed from the configuration of the domain (Dhcp.Servers of SYSVOL\<domain>\OADUC\Configuration.psd1), which only the administrators of the domain can write. The server itself is not changed.

## Parameters

### -Name

The name of the server, as Register-OADUCDhcpServer wrote it.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | Yes | 1 | None | No |

### -Directory

The domain (Get-OADUCDirectory, Import-OADUCDirectory), already read.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDirectory` | Yes | Named | None | No |

### -Server

Domain controller to read the domain from and write to: its DNS name. By default, the domain of the computer.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | Named | None | No |

### -Credential

Account to read the domain with, instead of the current identity (Kerberos).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `PSCredential` | No | Named | None | No |

### -UseSsl

LDAPS (port 636): the certificate of the server must be trusted by the system.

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
Unregister-OADUCDhcpServer -Name 'Kea lab'
```

## Related

- [Register-OADUCDhcpServer](register-oaducdhcpserver.md)
- [All the commands](../commands.md)
