# Set-OADUCObject

Changes an object or a container: its protection from accidental deletion.

_The help of the command, as `Get-Help Set-OADUCObject -Full` gives it._

## Syntax

```powershell
Set-OADUCObject [-Identity] <string> -ProtectedFromAccidentalDeletion <bool> [-PassThru] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-WhatIf] [-Confirm] [<CommonParameters>]
Set-OADUCObject [-Identity] <string> -ProtectedFromAccidentalDeletion <bool> -Directory <OADUCDirectory> [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

Protects an object or a container from accidental deletion, or no longer, as "Protect object from accidental deletion" of its properties in Active Directory Users and Computers: an explicit ACE denies Everyone to delete it (and the objects of its container). Written to the domain controller the domain is read from, then to the audit log; an add-on may refuse it (BeforeChange).

## Parameters

### -Identity

The object: distinguished name, account name (DOMAIN\name too), user principal name or name; or the objects of Get-OADUCObject or Find-OADUCObject, piped.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | Yes | 1 | None | Yes |

### -ProtectedFromAccidentalDeletion

$true: protected from accidental deletion; $false: no longer.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `Boolean` | Yes | Named | None | No |

### -PassThru

Gives the object changed.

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
Set-OADUCObject -Identity "OU=Staging,$($domain.Domain.DistinguishedName)" -ProtectedFromAccidentalDeletion $false
```

## Outputs

- `OADUCObject
OADUCContainer`

## Related

- [Remove-OADUCObject](remove-oaducobject.md)
- [All the commands](../commands.md)
