# Set-OADUCDnsRecord

Changes a record of a DNS zone integrated in Active Directory, as its properties in the DNS Manager do.

_The help of the command, as `Get-Help Set-OADUCDnsRecord -Full` gives it._

## Syntax

```powershell
Set-OADUCDnsRecord [-Record] <OADUCDnsRecord> [-Data <string[]>] [-Preference <int>] [-Priority <int>] [-Weight <int>] [-Port <int>] [-TimeToLive <int>] [-AgeRecord] [-UpdatePtr] [-PassThru] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-WhatIf] [-Confirm] [<CommonParameters>]
Set-OADUCDnsRecord [-Record] <OADUCDnsRecord> -Directory <OADUCDirectory> [-Data <string[]>] [-Preference <int>] [-Priority <int>] [-Weight <int>] [-Port <int>] [-TimeToLive <int>] [-AgeRecord] [-UpdatePtr] [-PassThru] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

The record (of Get-OADUCDnsRecord, piped) is replaced in its node over LDAP by the record changed, at once: only what is given changes (its data, its TTL, its aging...). The serial of the zone is incremented. A change that would give a record the zone has already, or an alias that would share its name, is refused; a record changed meanwhile too (Refresh).

The DNS server of Windows answers the change once it reads the directory again (every 3 minutes by default): a warning says so. The change is asked first to the add-ons, then written to the audit log (SetDnsRecord). -WhatIf says what would be changed.

## Parameters

### -Record

The record, of Get-OADUCDnsRecord, piped.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDnsRecord` | Yes | 1 | None | Yes |

### -Data

Its new data: the address (A, AAAA), the host (CNAME, NS, PTR, MX, SRV), the strings (TXT).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `String[]` | No | Named | None | No |

### -Preference

MX: its preference.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `Int32` | No | Named | `0` | No |

### -Priority

SRV: its priority.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `Int32` | No | Named | `0` | No |

### -Weight

SRV: its weight.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `Int32` | No | Named | `0` | No |

### -Port

SRV: its port.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `Int32` | No | Named | `0` | No |

### -TimeToLive

Its TTL in seconds.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `Int32` | No | Named | `0` | No |

### -AgeRecord

Refreshed now and deleted by the scavenging once stale; -AgeRecord:$false: static.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `SwitchParameter` | No | Named | None | No |

### -UpdatePtr

A, AAAA whose address changes: the pointer (PTR) of the old address that gives this host removed, one of the new address added to its reverse zone ("Update associated pointer (PTR) record" of the DNS Manager).

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `SwitchParameter` | No | Named | None | No |

### -PassThru

Gives the record changed.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `SwitchParameter` | No | Named | None | No |

### -Directory

The domain (Get-OADUCDirectory, Import-OADUCDirectory), already read.

| Type | Required | Position | Default value | Accepts pipeline input |
|---|---|---|---|---|
| `OADUCDirectory` | Yes | Named | None | No |

### -Server

Domain controller to read the domain from and write to: its DNS name. By default, the domain of the computer.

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
Get-OADUCDnsRecord -Zone corp.contoso.com -Name www -Type A | Set-OADUCDnsRecord -Data 10.0.0.31
```

### Example 2

```powershell
Get-OADUCDnsRecord -Zone corp.contoso.com -Name intranet | Set-OADUCDnsRecord -TimeToLive 300 -WhatIf
```

## Outputs

- `OADUCDnsRecord`

## Related

- [Get-OADUCDnsRecord](get-oaducdnsrecord.md)
- [Add-OADUCDnsRecord](add-oaducdnsrecord.md)
- [All the commands](../commands.md)
