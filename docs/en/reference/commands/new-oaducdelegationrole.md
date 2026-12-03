# New-OADUCDelegationRole

Defines a role of the delegation of control of the domain: tasks and permissions under a name.

_The help of the command, as `Get-Help New-OADUCDelegationRole -Full` gives it._

## Syntax

```powershell
New-OADUCDelegationRole [-Name] <string> [-Description <string>] [-Task <string[]>] [-Permission <hashtable[]>] [-PassThru] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-WhatIf] [-Confirm] [<CommonParameters>]
New-OADUCDelegationRole [-Name] <string> -Directory <OADUCDirectory> [-Description <string>] [-Task <string[]>] [-Permission <hashtable[]>] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
New-OADUCDelegationRole -Predefined -Directory <OADUCDirectory> [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
New-OADUCDelegationRole -Predefined [-PassThru] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

A role (a helpdesk, a team, a service) is written to the configuration of the domain (Delegation.Roles of SYSVOL\<domain>\OADUC\Configuration.psd1), for every console of the domain: its tasks (those of Get-OADUCDelegationTask) and its own permissions, as Add-OADUCObjectPermission takes them (without the account: the role gives them to the account it is granted to). Grant-OADUCDelegation -Role gives it on containers.

-Predefined adds the predefined roles of OADUC the domain has not yet, named in the language of the interface: Helpdesk, Account managers, Group managers, Group members, Workstation technicians, LAPS readers (left out when the schema has no LAPS), Readers, Group Policy links, Phone book. Once added, they are roles as the others: Set-OADUCDelegationRole and Remove-OADUCDelegationRole change and delete them.

Only the administrators of the domain write its configuration; its other settings are kept. A name already used is refused. -WhatIf says what would be written.

## Parameters

### -Name

The name of the role: Helpdesk Paris, Tier 1 servers...

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | Yes | 1 | None | No |

### -Description

What the role is for.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String` | No | Named | None | No |

### -Task

Its tasks, as Get-OADUCDelegationTask names them.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String[]` | No | Named | `@()` | No |

### -Permission

Its own permissions: tables @{ rights = 'ReadProperty', 'WriteProperty'; objectType = 'telephoneNumber'; appliesTo = 'Descendants'; inheritedObjectType = 'user' } (type: Allow, the default, or Deny).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `Hashtable[]` | No | Named | `@()` | No |

### -Predefined

Adds the predefined roles the domain has not yet, instead of a role of its own.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `SwitchParameter` | Yes | Named | None | No |

### -PassThru

Gives the role once written; with -Predefined, the roles added.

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
New-OADUCDelegationRole -Name 'Helpdesk' -Description 'The passwords of the users, the LAPS passwords' -Task ResetUserPasswords, UnlockUsers, ReadLapsPasswords
```

### Example 2

```powershell
New-OADUCDelegationRole -Predefined -PassThru | Format-Table Name, Tasks
```

### Example 3

```powershell
New-OADUCDelegationRole -Name 'Phone book' -Permission @{ rights = 'ReadProperty', 'WriteProperty'; objectType = 'telephoneNumber'; appliesTo = 'Descendants'; inheritedObjectType = 'user' }
```

## Outputs

- `OADUCDelegationRole`

## Related

- [Get-OADUCDelegationRole](get-oaducdelegationrole.md)
- [Grant-OADUCDelegation](grant-oaducdelegation.md)
- [All the commands](../commands.md)
