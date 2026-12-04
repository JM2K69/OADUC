# Show-OADUCDhcpManager

Opens the console of the DHCP servers of a domain, as the DHCP console of Windows, on Windows and Linux.

_L'aide de la commande, telle que `Get-Help Show-OADUCDhcpManager -Full` la donne (en anglais)._

## Syntaxe

```powershell
Show-OADUCDhcpManager [-Server <string>] [-Credential <pscredential>] [-UseSsl] [-Language <string>] [<CommonParameters>]
Show-OADUCDhcpManager -Directory <OADUCDirectory> [-Language <string>] [<CommonParameters>]
Show-OADUCDhcpManager -DhcpServer <OADUCDhcpServer[]> [-Language <string>] [<CommonParameters>]
```

## Description

The DHCP servers of the domain: those of Windows Server authorized in its Active Directory, and the servers of Kea and ISC dhcpd of Dhcp.Servers of its configuration (Register- OADUCDhcpServer). The tree: the servers, their scopes and server options; a scope its address pool, address leases, reservations (each with its options) and scope options. The list: what the node selected holds, its columns those of its kind (a double-click on a server, a scope, a folder or a reservation opens it).

A right-click gives what can be done where it is clicked: New Scope, New Exclusion Range, New Reservation, Add to Reservation (a lease), Configure Options, Activate and Deactivate (a scope of Windows), Credentials (the password of the API of Kea, the key of OMAPI of ISC dhcpd, kept for the session), Authorize a DHCP Server and Unauthorize (Windows), Delete and Properties. Each change goes through the commands of OADUC: the add-ons of the domain are asked first, and the change is written to its audit log.

Refresh (F5) reads the servers again. When the computer is in no domain and no -Server is given, the sample domain of OADUC is shown, as a demonstration.

Hosted on Avalonia UI under PowerShell 7.4+, as Start-OADUC; the call blocks until the window is closed.

## Paramètres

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

### -Directory

The domain (Get-OADUCDirectory, Import-OADUCDirectory), already read.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDirectory` | Oui | Nommé | Aucune | Non |

### -DhcpServer

The DHCP servers to show instead of those of the domain (Get-OADUCDhcpServer): a server of Kea or ISC dhcpd outside a domain, for instance.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `OADUCDhcpServer[]` | Oui | Nommé | Aucune | Non |

### -Language

Language of the interface: en-US, or a language of Resources/Strings (fr-FR); by default the language of the session, English when the module has no translation for it.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | `[cultureinfo]::CurrentUICulture.Name` | Non |

## Exemples

### Exemple 1

```powershell
Show-OADUCDhcpManager
```

### Exemple 2

```powershell
# Linux, a DHCP server of Windows: a Kerberos ticket first
kinit administrator@CONTOSO.COM
Show-OADUCDhcpManager -Server dc1.contoso.com
```

### Exemple 3

```powershell
Show-OADUCDhcpManager -DhcpServer (Get-OADUCDhcpServer -KeaUri http://kea1:8000/ -KeaCredential (Get-Credential kea-api))
```

## Voir aussi

- [Get-OADUCDhcpServer](get-oaducdhcpserver.md)
- [Get-OADUCDhcpScope](get-oaducdhcpscope.md)
- [Start-OADUC](start-oaduc.md)
- [Toutes les commandes](../commands.md)
