# Get-OADUCDelegationRole

The roles of the delegation of control of the domain: tasks and permissions under a name.

_The help of the command, as `Get-Help Get-OADUCDelegationRole -Full` gives it._

## Syntax

```powershell
Get-OADUCDelegationRole [[-Name] <string[]>] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [<CommonParameters>]
Get-OADUCDelegationRole [[-Name] <string[]>] -Directory <OADUCDirectory> [<CommonParameters>]
```

## Description

The roles the configuration of the domain defines (Delegation.Roles of SYSVOL\<domain>\OADUC\Configuration.psd1, the same for every console of the domain): for each one its name, its description, its tasks (those of Get-OADUCDelegationTask) and its own permissions. Grant-OADUCDelegation -Role gives one to users or groups on containers; Get-OADUCRoleAssignment says who holds which role where.

## Parameters

### -Name

Only these roles, by their name (wildcards).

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
Get-OADUCDelegationRole | Format-Table Name, Tasks, Description
```

## Outputs

- `OADUCDelegationRole`

## Related

- [New-OADUCDelegationRole](new-oaducdelegationrole.md)
- [All the commands](../commands.md)
