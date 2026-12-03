# Remove-OADUCDhcpLease

Deletes a lease of a scope: the server may give its address to another client.

_The help of the command, as `Get-Help Remove-OADUCDhcpLease -Full` gives it._

## Syntax

```powershell
Remove-OADUCDhcpLease [-Lease] <OADUCDhcpLease> [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

The deletion is asked to the add-ons of the domain, then made on the server and written to the audit log. The client still uses the address until it asks the server again; a reservation stays (delete it with Remove-OADUCDhcpReservation). Kea: lease4-del (hook lease_cmds). ISC dhcpd: the lease freed over OMAPI.

## Parameters

### -Lease

The lease (Get-OADUCDhcpLease).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDhcpLease` | Yes | 1 | None | Yes |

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
$scope | Get-OADUCDhcpLease -State Declined | Remove-OADUCDhcpLease
```

## Related

- [Get-OADUCDhcpLease](get-oaducdhcplease.md)
- [All the commands](../commands.md)
