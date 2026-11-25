# Get-OADUCObject

Gives the objects of a container: its users, groups, computers, contacts and other objects.

_The help of the command, as `Get-Help Get-OADUCObject -Full` gives it._

## Syntax

```powershell
Get-OADUCObject [[-Container] <string>] [-Type <string[]>] [-Advanced] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [<CommonParameters>]
Get-OADUCObject [[-Container] <string>] -Directory <OADUCDirectory> [-Type <string[]>] [-Advanced] [<CommonParameters>]
```

## Description

The objects of a container of the domain, as the list of Active Directory Users and Computers shows them, by name: the users (OADUCUser), the groups (OADUCGroup), the computers and the managed service accounts (OADUCComputer), the contacts (OADUCContact), and the other objects (OADUCObject: a printer, a shared folder...). ObjectClass gives the class of each.

One level only, and not the containers of the container (its organizational units and containers): the tree of the domain has them (Get-OADUCDirectory, GetContainers()), and they can be piped to this command to read their objects. The objects kept for the advanced view (showInAdvancedViewOnly) with -Advanced.

The container is read from the domain controller when the command runs (one search, paged), never kept: a domain of many objects is read container by container. With -Directory, the domain already read; else it is read first (-Server, else the domain of the computer). A directory imported from a file (Import-OADUCDirectory) gives the objects it holds.

## Parameters

### -Container

Distinguished name of the container: an organizational unit, a container (CN=Users...), the domain. The root of the domain by default.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | 1 | None | Yes |

### -Type

Only the objects of these types: User, Group, Computer, Contact, Other.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String[]` | No | Named | None | No |

### -Advanced

Also the objects kept for the advanced view of Active Directory Users and Computers.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `SwitchParameter` | No | Named | None | No |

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
Get-OADUCObject -Container 'CN=Users,DC=corp,DC=contoso,DC=com'
```

### Example 2

```powershell
# Linux, Samba AD: a Kerberos ticket first
kinit administrator@HARDENBOX.LABO
$domain = Get-OADUCDirectory -Server dc.hardenbox.labo
Get-OADUCObject -Directory $domain -Container "CN=Users,$($domain.Domain.DistinguishedName)" -Type User | Where-Object IsDisabled
```

### Example 3

```powershell
# The computers of every container of the domain
$domain.GetContainers() | Get-OADUCObject -Directory $domain -Type Computer |
    Format-Table Name, OperatingSystem, IsDisabled, DistinguishedName
```

## Outputs

- `OADUCObject`

## Related

- [Get-OADUCDirectory](get-oaducdirectory.md)
- [All the commands](../commands.md)
