# Set-OADUCObject

Changes an object or a container: its attributes, its protection from accidental deletion.

_The help of the command, as `Get-Help Set-OADUCObject -Full` gives it._

## Syntax

```powershell
Set-OADUCObject [-Identity] <string> [-Replace <hashtable>] [-Add <hashtable>] [-Remove <hashtable>] [-Clear <string[]>] [-ProtectedFromAccidentalDeletion <bool>] [-PassThru] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-WhatIf] [-Confirm] [<CommonParameters>]
Set-OADUCObject [-Identity] <string> -Directory <OADUCDirectory> [-Replace <hashtable>] [-Add <hashtable>] [-Remove <hashtable>] [-Clear <string[]>] [-ProtectedFromAccidentalDeletion <bool>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

Changes its attributes, as its property pages and the Attribute Editor of Active Directory Users and Computers do, and as Set-ADObject: -Replace gives an attribute its values (an empty one clears it), -Add and -Remove add values to an attribute of several values or remove some, -Clear clears attributes. Over LDAP in one request, the domain controller checking each value; the names, the groups, the passwords and what the domain controller keeps are not changed here (Rename-OADUCObject, Add-OADUCGroupMember, Set-OADUCAccountPassword).

Protects an object or a container from accidental deletion, or no longer, as "Protect object from accidental deletion" of its properties in Active Directory Users and Computers: an explicit ACE denies Everyone to delete it (and the objects of its container). Written to the domain controller the domain is read from, then to the audit log; an add-on may refuse it (BeforeChange).

## Parameters

### -Identity

The object: distinguished name, account name (DOMAIN\name too), user principal name or name; or the objects of Get-OADUCObject or Find-OADUCObject, piped.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | Yes | 1 | None | Yes |

### -Replace

The attributes and their new values: @{ description = 'Helpdesk'; otherTelephone = '01 02', '03 04' }.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `Hashtable` | No | Named | None | No |

### -Add

Values added to attributes of several values: @{ otherTelephone = '05 06' }.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `Hashtable` | No | Named | None | No |

### -Remove

Values removed from attributes of several values.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `Hashtable` | No | Named | None | No |

### -Clear

The attributes cleared: their values removed.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String[]` | No | Named | None | No |

### -ProtectedFromAccidentalDeletion

$true: protected from accidental deletion; $false: no longer.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `Boolean` | No | Named | None | No |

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

### Example 2

```powershell
Set-OADUCObject -Identity amartin -Replace @{ title = 'Accountant'; department = 'Finance' } -Clear pager
```

### Example 3

```powershell
Get-OADUCObject -Container 'OU=Users,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com' -Type User | Set-OADUCObject -Replace @{ company = 'Contoso' } -WhatIf
```

## Outputs

- `OADUCObject
OADUCContainer`

## Related

- [Remove-OADUCObject](remove-oaducobject.md)
- [All the commands](../commands.md)
