# Grant-OADUCDelegation

Delegates the control of containers to users or groups, for common tasks.

_The help of the command, as `Get-Help Grant-OADUCDelegation -Full` gives it._

## Syntax

```powershell
Grant-OADUCDelegation [-Identity] <string> [-Principal <string[]>] [-Task <string[]>] [-Role <string[]>] [-PassThru] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-WhatIf] [-Confirm] [<CommonParameters>]
Grant-OADUCDelegation [-Identity] <string> -Directory <OADUCDirectory> [-Principal <string[]>] [-Task <string[]>] [-Role <string[]>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

As the Delegation of Control Wizard of Active Directory Users and Computers: for each task (Get-OADUCDelegationTask), the entries it needs are set on the container for each account, as the wizard of Windows sets them (Reset user passwords: Reset Password and pwdLastSet on the descendant users...); those the container has already are left. The tasks of LAPS set the entries of the attributes of LAPS the schema of the forest has; Let the computers write their own LAPS password is for SELF, without -Principal. The tasks of the DNS are delegated on a zone (ManageDnsRecords, ManageDnsZone) or on the container of the zones of a partition, CN=MicrosoftDNS (ManageDnsZones); the roles of the domain on its containers only.

Each entry is asked first to the add-ons, then written to the audit log (AddPermission). -WhatIf says what would be delegated.

## Parameters

### -Identity

The containers: an organizational unit, a container or the domain, by its distinguished name or name; the objects of Get-OADUCObject, piped; or a zone of the DNS, or CN=MicrosoftDNS of a partition, by its distinguished name (Get-OADUCDnsZone, piped).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | Yes | 1 | None | Yes |

### -Principal

The users or groups: their name, account name, DOMAIN\name, a well-known name or a SID.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String[]` | No | Named | None | No |

### -Task

The tasks, as Get-OADUCDelegationTask names them.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String[]` | No | Named | `@()` | No |

### -Role

The roles of the configuration of the domain, by their name (Get-OADUCDelegationRole): their tasks and their own permissions.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String[]` | No | Named | `@()` | No |

### -PassThru

Gives the delegations of the container to these accounts once done (Get-OADUCDelegation).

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
Grant-OADUCDelegation -Identity 'OU=Users,OU=Lyon,OU=Sites,DC=corp,DC=contoso,DC=com' -Principal 'GG-Lyon-Helpdesk' -Task ResetUserPasswords, UnlockUsers
```

### Example 2

```powershell
Grant-OADUCDelegation -Identity 'OU=Workstations,OU=Lyon,OU=Sites,DC=corp,DC=contoso,DC=com' -Principal 'GG-Lyon-Helpdesk' -Task ReadLapsPasswords -WhatIf
```

### Example 3

```powershell
Grant-OADUCDelegation -Identity 'OU=Lyon,OU=Sites,DC=corp,DC=contoso,DC=com' -Principal 'GG-Lyon-Helpdesk' -Role 'Helpdesk'
```

### Example 4

```powershell
Get-OADUCDnsZone -Name corp.contoso.com | Grant-OADUCDelegation -Principal 'GG-DNS-Operators' -Task ManageDnsRecords
```

## Outputs

- `OADUCDelegation`

## Related

- [Revoke-OADUCDelegation](revoke-oaducdelegation.md)
- [Get-OADUCDelegationTask](get-oaducdelegationtask.md)
- [All the commands](../commands.md)
