# Get-OADUCObjectPermission

The permission entries of objects of the directory, in words: who may do what on them.

_The help of the command, as `Get-Help Get-OADUCObjectPermission -Full` gives it._

## Syntax

```powershell
Get-OADUCObjectPermission [-Identity] <string> [-Principal <string[]>] [-Explicit] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [<CommonParameters>]
Get-OADUCObjectPermission [-Identity] <string> -Directory <OADUCDirectory> [-Principal <string[]>] [-Explicit] [<CommonParameters>]
```

## Description

The entries of the DACL of each object, as Get-OADUCObjectSecurity gives them in its Permissions: the account, Allow or Deny, the access in words, what it applies to, and for an inherited entry the container it comes from. -Principal keeps those of an account, -Explicit those set on the object itself (not inherited).

## Parameters

### -Identity

The objects or containers: their distinguished name, account name or name; the objects of Get-OADUCObject and Find-OADUCObject, piped.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | Yes | 1 | None | Yes |

### -Principal

Only the entries of these accounts: their name as the entries give it (CORP\Helpdesk, with wildcards), their account name (Helpdesk) or their SID.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String[]` | No | Named | None | No |

### -Explicit

Only the entries set on the object itself, not those it inherits.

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
Get-OADUCObjectPermission -Identity 'OU=Users,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com' -Explicit
```

### Example 2

```powershell
Get-OADUCObject -Container 'OU=Sites,DC=corp,DC=contoso,DC=com' -Type OrganizationalUnit |
    Get-OADUCObjectPermission -Principal 'GG-Helpdesk' | Format-Table Access, AppliesTo
```

## Outputs

- `OADUCPermission`

## Related

- [Get-OADUCObjectSecurity](get-oaducobjectsecurity.md)
- [All the commands](../commands.md)
