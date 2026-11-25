# Remove-OADUCObject

Deletes an object or a container, as Delete of Active Directory Users and Computers.

_The help of the command, as `Get-Help Remove-OADUCObject -Full` gives it._

## Syntax

```powershell
Remove-OADUCObject [-Identity] <string> [-Recursive] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-WhatIf] [-Confirm] [<CommonParameters>]
Remove-OADUCObject [-Identity] <string> -Directory <OADUCDirectory> [-Recursive] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

Deletes an object (a user, a group, a computer, a contact) or a container. One protected from accidental deletion is refused (Set-OADUCObject -ProtectedFromAccidentalDeletion $false first), and a container that holds objects unless -Recursive: then with all of them (the tree delete of the domain controller, which refuses it when one of them is protected). The domain controller refuses the objects of the system. Written to the domain controller the domain is read from, then to the audit log; an add-on may refuse it (BeforeChange).

It asks to confirm: -Confirm:$false not to.

## Parameters

### -Identity

The object: distinguished name, account name (DOMAIN\name too), user principal name or name; or the objects of Get-OADUCObject or Find-OADUCObject, piped.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | Yes | 1 | None | Yes |

### -Recursive

A container is deleted with all of the objects it contains.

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
Remove-OADUCObject -Identity "CN=Paul Lambert (supplier),OU=Users,OU=Paris,OU=Sites,$($domain.Domain.DistinguishedName)"
```

### Example 2

```powershell
# An organizational unit and what it holds, its protection cleared first
$unit = "OU=Staging,$($domain.Domain.DistinguishedName)"
Set-OADUCObject -Directory $domain -Identity $unit -ProtectedFromAccidentalDeletion $false
Remove-OADUCObject -Directory $domain -Identity $unit -Recursive -Confirm:$false
```

## Related

- [Set-OADUCObject](set-oaducobject.md)
- [All the commands](../commands.md)
