# Get-OADUCDelegation

The tasks the control of containers is delegated for, and to whom.

_The help of the command, as `Get-Help Get-OADUCDelegation -Full` gives it._

## Syntax

```powershell
Get-OADUCDelegation [-Identity] <string> [-Principal <string[]>] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [<CommonParameters>]
Get-OADUCDelegation [-Identity] <string> -Directory <OADUCDirectory> [-Principal <string[]>] [<CommonParameters>]
```

## Description

Read from the entries set on each container (not those it inherits): for each account they are set for, each task of Get-OADUCDelegationTask whose entries are all there (State Granted), or some of them (State Partial, Missing: how many are not). A delegation made with the Delegation of Control Wizard of Active Directory Users and Computers is found as well as one made by Grant-OADUCDelegation.

## Parameters

### -Identity

The containers: an organizational unit, a container or the domain, by its distinguished name or name; the objects of Get-OADUCObject, piped.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | Yes | 1 | None | Yes |

### -Principal

Only the delegations to these accounts: their name as the delegations give it (wildcards), their account name or their SID.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String[]` | No | Named | None | No |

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
Get-OADUCDelegation -Identity 'OU=Users,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
```

## Outputs

- `OADUCDelegation`

## Related

- [Grant-OADUCDelegation](grant-oaducdelegation.md)
- [All the commands](../commands.md)
