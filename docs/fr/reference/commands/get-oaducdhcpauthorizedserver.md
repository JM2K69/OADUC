# Get-OADUCDhcpAuthorizedServer

The DHCP servers authorized in a domain: the DHCP servers of Windows give addresses only once authorized.

_L'aide de la commande, telle que `Get-Help Get-OADUCDhcpAuthorizedServer -Full` la donne (en anglais)._

## Syntaxe

```powershell
Get-OADUCDhcpAuthorizedServer [[-DnsName] <string[]>] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [<CommonParameters>]
Get-OADUCDhcpAuthorizedServer [[-DnsName] <string[]>] -Directory <OADUCDirectory> [<CommonParameters>]
```

## Description

The servers Active Directory lists in CN=NetServices,CN=Services of the configuration of the forest, as Get-DhcpServerInDC gives them: an object dHCPClass by server and its addresses (dhcpServers), and the older list of CN=DhcpRoot. A DHCP server of Windows member of the domain gives no address while it is not authorized; Kea and ISC dhcpd do not read it.

## Paramètres

### -DnsName

Only these servers, by their DNS name (wildcards).

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String[]` | Non | 1 | Aucune | Non |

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
Get-OADUCDhcpAuthorizedServer -Server dc.hardenbox.labo
```

## Sorties

- `OADUCDhcpAuthorizedServer`

## Voir aussi

- [Add-OADUCDhcpAuthorizedServer](add-oaducdhcpauthorizedserver.md)
- [Remove-OADUCDhcpAuthorizedServer](remove-oaducdhcpauthorizedserver.md)
- [Toutes les commandes](../commands.md)
