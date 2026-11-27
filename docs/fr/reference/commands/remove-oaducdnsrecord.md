# Remove-OADUCDnsRecord

Deletes records of a DNS zone integrated in Active Directory, as the DNS Manager does.

_L'aide de la commande, telle que `Get-Help Remove-OADUCDnsRecord -Full` la donne (en anglais)._

## Syntaxe

```powershell
Remove-OADUCDnsRecord [-Record] <OADUCDnsRecord> [-RemovePtr] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-WhatIf] [-Confirm] [<CommonParameters>]
Remove-OADUCDnsRecord [-Record] <OADUCDnsRecord> -Directory <OADUCDirectory> [-RemovePtr] [-WhatIf] [-Confirm] [<CommonParameters>]
```

## Description

Each record (of Get-OADUCDnsRecord, piped) is removed from its node over LDAP; the node of its last record is tombstoned, as the DNS server does (dNSTombstoned: the deletion replicates, the server removes the node later). The serial of the zone is incremented. -RemovePtr removes too the pointer (PTR) of a host (A, AAAA) that gives this host in the reverse zone of its address.

The DNS server of Windows answers the change once it reads the directory again (every 3 minutes by default): a warning says so. Each deletion is asked first to the add-ons, then written to the audit log (RemoveDnsRecord). -WhatIf says what would be deleted; -Confirm asks for each record.

## Paramètres

### -Record

The records, of Get-OADUCDnsRecord, piped.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDnsRecord` | Oui | 1 | Aucune | Oui |

### -RemovePtr

A, AAAA: their pointer (PTR) removed too.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SwitchParameter` | Non | Nommé | Aucune | Non |

### -Directory

The domain (Get-OADUCDirectory, Import-OADUCDirectory), already read.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDirectory` | Oui | Nommé | Aucune | Non |

### -Server

Domain controller to read the domain from and write to: its DNS name. By default, the domain of the computer.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -Credential

Account to read the domain with, instead of the current identity (Kerberos).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `PSCredential` | Non | Nommé | Aucune | Non |

### -UseSsl

LDAPS (port 636): the certificate of the server must be trusted by the system.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SwitchParameter` | Non | Nommé | Aucune | Non |

### -WhatIf

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SwitchParameter` | Non | Nommé | Aucune | Non |

### -Confirm

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SwitchParameter` | Non | Nommé | Aucune | Non |

## Exemples

### Exemple 1

```powershell
Get-OADUCDnsRecord -Zone corp.contoso.com -Name www | Remove-OADUCDnsRecord -RemovePtr
```

## Voir aussi

- [Get-OADUCDnsRecord](get-oaducdnsrecord.md)
- [Add-OADUCDnsRecord](add-oaducdnsrecord.md)
- [Toutes les commandes](../commands.md)
