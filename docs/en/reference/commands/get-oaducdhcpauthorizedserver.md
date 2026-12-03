# Get-OADUCDhcpAuthorizedServer

The DHCP servers authorized in a domain: the DHCP servers of Windows give addresses only once authorized.

_The help of the command, as `Get-Help Get-OADUCDhcpAuthorizedServer -Full` gives it._

## Syntax

```powershell
Get-OADUCDhcpAuthorizedServer [[-DnsName] <string[]>] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [<CommonParameters>]
Get-OADUCDhcpAuthorizedServer [[-DnsName] <string[]>] -Directory <OADUCDirectory> [<CommonParameters>]
```

## Description

The servers Active Directory lists in CN=NetServices,CN=Services of the configuration of the forest, as Get-DhcpServerInDC gives them: an object dHCPClass by server and its addresses (dhcpServers), and the older list of CN=DhcpRoot. A DHCP server of Windows member of the domain gives no address while it is not authorized; Kea and ISC dhcpd do not read it.

## Parameters

### -DnsName

Only these servers, by their DNS name (wildcards).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String[]` | No | 1 | None | No |

### -Directory

The domain (Get-OADUCDirectory, Import-OADUCDirectory), already read.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDirectory` | Yes | Named | None | No |

### -Server

Domain controller to read the domain from: its DNS name. By default, the domain of the computer.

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

## Examples

### Example 1

```powershell
Get-OADUCDhcpAuthorizedServer -Server dc.hardenbox.labo
```

## Outputs

- `OADUCDhcpAuthorizedServer`

## Related

- [Add-OADUCDhcpAuthorizedServer](add-oaducdhcpauthorizedserver.md)
- [Remove-OADUCDhcpAuthorizedServer](remove-oaducdhcpauthorizedserver.md)
- [All the commands](../commands.md)
