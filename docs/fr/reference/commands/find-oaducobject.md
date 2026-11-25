# Find-OADUCObject

Finds the users, groups, computers and contacts of a container and of those below it, by their name.

_L'aide de la commande, telle que `Get-Help Find-OADUCObject -Full` la donne (en anglais)._

## Syntaxe

```powershell
Find-OADUCObject [[-Name] <string>] [-SearchBase <string>] [-Type <string[]>] [-Advanced] [-First <int>] [-Server <string>] [-Credential <pscredential>] [-UseSsl] [<CommonParameters>]
Find-OADUCObject [[-Name] <string>] -Directory <OADUCDirectory> [-SearchBase <string>] [-Type <string[]>] [-Advanced] [-First <int>] [<CommonParameters>]
```

## Description

As Find Users, Contacts, and Groups of Active Directory Users and Computers: the objects whose name is like the text, by ambiguous name resolution. The domain controller compares the text with the beginning of the name, the display name, the given name, the surname and the account (sAMAccountName); "Alice Martin" also finds the given name Alice with the surname Martin. Without -Name, every object of the types asked.

The search reads the container given and every container below it (the domain by default), in one search of the domain controller, and gives the objects found by name: users (OADUCUser), groups (OADUCGroup), computers and managed service accounts (OADUCComputer), contacts (OADUCContact). -First stops after that many objects (1000 by default; 0: all): a search of a large domain says so rather than reading it all. Their DistinguishedName tells where each one is.

With -Directory, the domain already read; else it is read first (-Server, else the domain of the computer). A directory imported from a file (Import-OADUCDirectory) is searched in memory, the same way.

## Paramètres

### -Name

The text to find: the beginning of a name, of a display name, of a given name or a surname, of an account. Every object of the types without it.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | 1 | Aucune | Non |

### -SearchBase

Distinguished name of the container searched, with the containers below it. The domain by default.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String` | Non | Nommé | Aucune | Non |

### -Type

Only the objects of these types: User, Group, Computer, Contact. All four by default.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `String[]` | Non | Nommé | Aucune | Non |

### -Advanced

Also the objects kept for the advanced view of Active Directory Users and Computers.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `SwitchParameter` | Non | Nommé | Aucune | Non |

### -First

The number of objects found at most; 0 for all of them.

| Type | Obligatoire | Position | Valeur par défaut | Accepte le pipeline |
|---|---|---|---|---|
| `Int32` | Non | Nommé | `1000` | Non |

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
Find-OADUCObject -Name 'martin'
```

### Exemple 2

```powershell
# Linux, Samba AD: a Kerberos ticket first
kinit administrator@HARDENBOX.LABO
Find-OADUCObject -Server dc.hardenbox.labo -Name 'adm' -Type Group | Format-Table Name, Scope, DistinguishedName
```

### Exemple 3

```powershell
# The disabled users of an organizational unit and of those below it
$domain = Get-OADUCDirectory
Find-OADUCObject -Directory $domain -SearchBase "OU=Sites,$($domain.Domain.DistinguishedName)" -Type User -First 0 | Where-Object IsDisabled
```

## Sorties

- `OADUCObject`

## Voir aussi

- [Get-OADUCObject](get-oaducobject.md)
- [Show-OADUCUsersAndComputers](show-oaducusersandcomputers.md)
- [Toutes les commandes](../commands.md)
