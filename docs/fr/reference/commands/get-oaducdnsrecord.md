# Get-OADUCDnsRecord

The records of a DNS zone integrated in Active Directory, as the DNS console lists them.

_L'aide de la commande, telle que `Get-Help Get-OADUCDnsRecord -Full` la donne (en anglais)._

## Syntaxe

```powershell
Get-OADUCDnsRecord [-Zone] <Object> [[-Name] <string[]>] [-Type <string[]>] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [<CommonParameters>]
Get-OADUCDnsRecord [-Zone] <Object> [[-Name] <string[]>] -Directory <OADUCDirectory> [-Type <string[]>] [<CommonParameters>]
```

## Description

The records of the zone read over LDAP, for Windows and Samba AD domains alike: the values of dnsRecord of its dnsNode objects, a node deleted (tombstoned) left out. For each one its name in the zone (@ for the zone itself) and its full name, its type (A, AAAA, CNAME, MX, NS, PTR, SRV, TXT, SOA...), its data as the DNS console shows it, its TTL, and when the computer that registered it last refreshed it (its TimeStamp, for the aging; none for a static record); the fields of its type too (Address, Target, Preference, Priority, Weight, Port, Text, and those of the SOA). The zone itself first, then by name.

## Paramètres

### -Zone

The zone: its name, or a zone of Get-OADUCDnsZone, piped.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `Object` | Oui | 1 | Aucune | Oui |

### -Name

Only these records, by their name in the zone or their full name (wildcards).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String[]` | Non | 2 | Aucune | Non |

### -Type

Only the records of these types.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String[]` | Non | Nommé | Aucune | Non |

### -Directory

The domain (Get-OADUCDirectory, Import-OADUCDirectory), already read.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDirectory` | Oui | Nommé | Aucune | Non |

### -Server

Domain controller to read the domain from: its DNS name. By default, the domain of the computer.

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

## Exemples

### Exemple 1

```powershell
Get-OADUCDnsRecord -Zone corp.contoso.com -Type A, AAAA
```

### Exemple 2

```powershell
Get-OADUCDnsZone -Name '_msdcs.*' | Get-OADUCDnsRecord -Type SRV | Format-Table HostName, Data
```

## Sorties

- `OADUCDnsRecord`

## Voir aussi

- [Get-OADUCDnsZone](get-oaducdnszone.md)
- [Toutes les commandes](../commands.md)
