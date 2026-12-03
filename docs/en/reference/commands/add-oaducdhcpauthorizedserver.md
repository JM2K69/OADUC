# Add-OADUCDhcpAuthorizedServer

Authorizes a DHCP server in a domain, as Add-DhcpServerInDC and "Authorize" of the DHCP console of Windows do.

_The help of the command, as `Get-Help Add-OADUCDhcpAuthorizedServer -Full` gives it._

## Syntax

```powershell
Add-OADUCDhcpAuthorizedServer [-DnsName] <string> [-IPAddress] <string> [-PassThru] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-WhatIf] [-Confirm] [<CommonParameters>]
Add-OADUCDhcpAuthorizedServer [-DnsName] <string> [-IPAddress] <string> -Directory <OADUCDirectory> [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

The object of the server is created in CN=NetServices,CN=Services of the configuration of the forest (CN=<its DNS name>, dHCPClass, its address in dhcpServers), or its address added to it; CN=DhcpRoot is created first when the forest has none (Samba AD). Only the administrators of the forest (Enterprise Admins) can write there. The change is asked to the add-ons of the domain and written to its audit log. The DHCP server of Windows starts giving addresses once it reads its authorization again (at its start, then every hour).

## Parameters

### -DnsName

The DNS name of the server: dhcp1.contoso.com.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | Yes | 1 | None | No |

### -IPAddress

Its IPv4 address.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | Yes | 2 | None | No |

### -PassThru

Gives the server authorized.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `SwitchParameter` | No | Named | None | No |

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
Add-OADUCDhcpAuthorizedServer -DnsName dhcp1.contoso.com -IPAddress 10.0.0.20
```

## Outputs

- `OADUCDhcpAuthorizedServer`

## Related

- [Remove-OADUCDhcpAuthorizedServer](remove-oaducdhcpauthorizedserver.md)
- [All the commands](../commands.md)
